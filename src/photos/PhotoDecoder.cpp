#include "PhotoDecoder.hpp"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QMutexLocker>
#include <QRunnable>
#include <QStandardPaths>
#include <QThreadPool>
#include <QUrl>

#include <algorithm>

namespace os::photos {

namespace {

QString normalizeExt(QString ext) {
    ext = ext.trimmed().toLower();
    if (ext.startsWith('.')) {
        ext.remove(0, 1);
    }
    if (ext == QStringLiteral("jpeg")) return QStringLiteral("jpg");
    if (ext == QStringLiteral("tif")) return QStringLiteral("tiff");
    if (ext == QStringLiteral("svgz")) return QStringLiteral("svg");
    if (ext == QStringLiteral("heif")) return QStringLiteral("heic");
    return ext;
}

class ThumbnailResponse : public QQuickImageResponse, public QRunnable {
public:
    ThumbnailResponse(QString filePath,
                      QSize requestedSize,
                      QString cacheDir,
                      QCache<QString, QImage>* memoryCache,
                      QMutex* mutex)
        : filePath_(std::move(filePath)),
          requestedSize_(requestedSize),
          cacheDir_(std::move(cacheDir)),
          memoryCache_(memoryCache),
          mutex_(mutex) {
        setAutoDelete(false);
    }

    QQuickTextureFactory* textureFactory() const override {
        return QQuickTextureFactory::textureFactoryForImage(image_);
    }

    QString errorString() const override {
        return error_;
    }

    void run() override {
        const int targetEdge = requestedSize_.isValid()
            ? std::clamp(std::max(requestedSize_.width(), requestedSize_.height()), 96, 512)
            : 320;
        const QFileInfo fi(filePath_);
        const qint64 mtime = fi.lastModified().toMSecsSinceEpoch();
        const QString cacheKey = QStringLiteral("%1|%2|%3").arg(filePath_).arg(mtime).arg(targetEdge);

        {
            QMutexLocker lock(mutex_);
            if (QImage* cached = memoryCache_->object(cacheKey)) {
                image_ = *cached;
                emit finished();
                return;
            }
        }

        const QByteArray hash = QCryptographicHash::hash(cacheKey.toUtf8(), QCryptographicHash::Sha256).toHex();
        const QString diskCachePath = cacheDir_.isEmpty()
            ? QString()
            : QDir(cacheDir_).filePath(QString::fromLatin1(hash) + QStringLiteral(".png"));

        if (!diskCachePath.isEmpty() && QFileInfo::exists(diskCachePath)) {
            QImage diskImg(diskCachePath);
            if (!diskImg.isNull()) {
                {
                    QMutexLocker lock(mutex_);
                    memoryCache_->insert(cacheKey, new QImage(diskImg), std::max<qsizetype>(1, diskImg.sizeInBytes() / 1024));
                }
                image_ = diskImg;
                emit finished();
                return;
            }
        }

        QString err;
        QImage decoded = PhotoDecoder::decodeThumbnail(filePath_, targetEdge, &err);
        if (!decoded.isNull()) {
            if (!diskCachePath.isEmpty()) {
                QDir().mkpath(cacheDir_);
                decoded.save(diskCachePath, "PNG");
            }
            {
                QMutexLocker lock(mutex_);
                memoryCache_->insert(cacheKey, new QImage(decoded), std::max<qsizetype>(1, decoded.sizeInBytes() / 1024));
            }
            image_ = decoded;
        } else {
            error_ = err.isEmpty() ? QStringLiteral("Unable to decode image.") : err;
        }
        emit finished();
    }

private:
    QString filePath_;
    QSize requestedSize_;
    QString cacheDir_;
    QCache<QString, QImage>* memoryCache_ = nullptr;
    QMutex* mutex_ = nullptr;
    QImage image_;
    QString error_;
};

} // namespace

QStringList PhotoDecoder::knownExtensions() {
    return {
        QStringLiteral("jpg"), QStringLiteral("jpeg"), QStringLiteral("png"),
        QStringLiteral("webp"), QStringLiteral("avif"), QStringLiteral("heic"),
        QStringLiteral("heif"), QStringLiteral("bmp"), QStringLiteral("gif"),
        QStringLiteral("tif"), QStringLiteral("tiff"), QStringLiteral("svg"),
        QStringLiteral("svgz"), QStringLiteral("jxl"), QStringLiteral("ico"),
        QStringLiteral("icns"), QStringLiteral("psd"),
        QStringLiteral("cr2"), QStringLiteral("cr3"), QStringLiteral("nef"),
        QStringLiteral("arw"), QStringLiteral("dng"), QStringLiteral("raf"),
        QStringLiteral("orf")
    };
}

QStringList PhotoDecoder::rawExtensions() {
    return {
        QStringLiteral("cr2"), QStringLiteral("cr3"), QStringLiteral("nef"),
        QStringLiteral("arw"), QStringLiteral("dng"), QStringLiteral("raf"),
        QStringLiteral("orf")
    };
}

bool PhotoDecoder::isKnownImageExtension(const QString& ext) {
    return knownExtensions().contains(ext.trimmed().toLower());
}

bool PhotoDecoder::isKnownImageFile(const QString& filePath) {
    return isKnownImageExtension(QFileInfo(filePath).suffix());
}

QStringList PhotoDecoder::runtimeSupportedFormats() {
    QStringList out;
    const QList<QByteArray> fmts = QImageReader::supportedImageFormats();
    for (const QByteArray& b : fmts) {
        const QString f = QString::fromLatin1(b).trimmed().toLower();
        if (!f.isEmpty() && !out.contains(f)) {
            out.append(f);
        }
    }
    out.sort();
    return out;
}

bool PhotoDecoder::isFormatSupportedAtRuntime(const QString& ext) {
    const QString norm = normalizeExt(ext);
    const QStringList supported = runtimeSupportedFormats();
    if (norm == QStringLiteral("jpg")) {
        return supported.contains(QStringLiteral("jpg")) || supported.contains(QStringLiteral("jpeg"));
    }
    if (norm == QStringLiteral("tiff")) {
        return supported.contains(QStringLiteral("tiff")) || supported.contains(QStringLiteral("tif"));
    }
    if (norm == QStringLiteral("heic")) {
        return supported.contains(QStringLiteral("heic")) || supported.contains(QStringLiteral("heif"));
    }
    return supported.contains(norm);
}

QVariantList PhotoDecoder::formatAvailabilityReport() {
    struct Family {
        const char* name;
        const char* ext;
    };
    static const Family families[] = {
        {"JPEG / JPG", "jpg"},
        {"PNG", "png"},
        {"WebP", "webp"},
        {"AVIF", "avif"},
        {"HEIC / HEIF", "heic"},
        {"BMP", "bmp"},
        {"GIF (Animated)", "gif"},
        {"TIFF", "tiff"},
        {"SVG", "svg"},
        {"JPEG XL", "jxl"},
        {"ICO", "ico"},
        {"ICNS", "icns"},
        {"PSD", "psd"},
        {"Camera RAW (DNG/CR2/NEF/ARW)", "dng"}
    };
    QVariantList list;
    for (const auto& f : families) {
        QVariantMap row;
        row.insert(QStringLiteral("name"), QString::fromLatin1(f.name));
        row.insert(QStringLiteral("available"), isFormatSupportedAtRuntime(QString::fromLatin1(f.ext)));
        list.append(row);
    }
    return list;
}

PhotoMetadata PhotoDecoder::probeMetadata(const QString& filePath) {
    PhotoMetadata meta;
    const QFileInfo fi(filePath);
    meta.filePath = fi.absoluteFilePath();
    meta.fileName = fi.fileName();
    meta.fileSizeBytes = fi.size();
    meta.modifiedMs = fi.lastModified().toMSecsSinceEpoch();

    if (!fi.exists() || !fi.isFile()) {
        meta.errorText = QStringLiteral("File does not exist.");
        return meta;
    }
    if (!fi.isReadable()) {
        meta.errorText = QStringLiteral("Permission denied reading file.");
        return meta;
    }

    QImageReader reader(meta.filePath);
    reader.setAutoTransform(true);
    const QByteArray fmt = reader.format();
    meta.format = fmt.isEmpty() ? fi.suffix().toUpper() : QString::fromLatin1(fmt).toUpper();
    meta.animated = reader.supportsAnimation();

    const QSize sz = reader.size();
    if (sz.isValid()) {
        meta.width = sz.width();
        meta.height = sz.height();
    }

    if (!reader.canRead()) {
        const QString ext = fi.suffix().toLower();
        if (!isFormatSupportedAtRuntime(ext)) {
            meta.errorText = QStringLiteral("No Qt image decoder plugin installed for .%1 files.").arg(ext);
        } else {
            meta.errorText = reader.errorString().isEmpty()
                ? QStringLiteral("Corrupt or unreadable image file.")
                : reader.errorString();
        }
        meta.decodable = false;
        return meta;
    }

    meta.decodable = true;
    return meta;
}

QImage PhotoDecoder::decodeThumbnail(const QString& filePath, int maxEdge, QString* errorOut) {
    QImageReader reader(filePath);
    reader.setAutoTransform(true);
    if (!reader.canRead()) {
        if (errorOut) {
            const QString ext = QFileInfo(filePath).suffix().toLower();
            *errorOut = isFormatSupportedAtRuntime(ext)
                ? (reader.errorString().isEmpty() ? QStringLiteral("Cannot decode image.") : reader.errorString())
                : QStringLiteral("No decoder plugin installed for .%1.").arg(ext);
        }
        return {};
    }

    const QSize orig = reader.size();
    if (orig.isValid() && (orig.width() > maxEdge || orig.height() > maxEdge)) {
        const QSize scaled = orig.scaled(maxEdge, maxEdge, Qt::KeepAspectRatio);
        if (scaled.isValid() && !scaled.isEmpty()) {
            reader.setScaledSize(scaled);
        }
    }

    QImage img = reader.read();
    if (img.isNull()) {
        if (errorOut) {
            *errorOut = reader.errorString().isEmpty() ? QStringLiteral("Image decode failed.") : reader.errorString();
        }
        return {};
    }
    if (img.width() > maxEdge || img.height() > maxEdge) {
        img = img.scaled(maxEdge, maxEdge, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    return img;
}

QImage PhotoDecoder::decodeFullImage(const QString& filePath, int maxDimension, QString* errorOut) {
    QImageReader reader(filePath);
    reader.setAutoTransform(true);
    if (!reader.canRead()) {
        if (errorOut) {
            const QString ext = QFileInfo(filePath).suffix().toLower();
            *errorOut = isFormatSupportedAtRuntime(ext)
                ? (reader.errorString().isEmpty() ? QStringLiteral("Cannot decode image.") : reader.errorString())
                : QStringLiteral("No decoder plugin installed for .%1.").arg(ext);
        }
        return {};
    }

    const QSize orig = reader.size();
    if (orig.isValid() && (orig.width() > maxDimension || orig.height() > maxDimension)) {
        reader.setScaledSize(orig.scaled(maxDimension, maxDimension, Qt::KeepAspectRatio));
    }

    QImage img = reader.read();
    if (img.isNull() && errorOut) {
        *errorOut = reader.errorString().isEmpty() ? QStringLiteral("Corrupt or unsupported image.") : reader.errorString();
    }
    return img;
}

QVariantMap PhotoDecoder::metadataToVariant(const PhotoMetadata& meta) {
    QVariantMap m;
    m.insert(QStringLiteral("filePath"), meta.filePath);
    m.insert(QStringLiteral("fileName"), meta.fileName);
    m.insert(QStringLiteral("format"), meta.format);
    m.insert(QStringLiteral("width"), meta.width);
    m.insert(QStringLiteral("height"), meta.height);
    m.insert(QStringLiteral("fileSizeBytes"), meta.fileSizeBytes);
    m.insert(QStringLiteral("modifiedMs"), meta.modifiedMs);
    m.insert(QStringLiteral("animated"), meta.animated);
    m.insert(QStringLiteral("decodable"), meta.decodable);
    m.insert(QStringLiteral("errorText"), meta.errorText);
    return m;
}

PhotoThumbnailProvider::PhotoThumbnailProvider(const QString& cacheDir)
    : cacheDir_(cacheDir),
      memoryCache_(64 * 1024) {
    if (cacheDir_.isEmpty()) {
        cacheDir_ = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) +
                    QStringLiteral("/os/photos/thumbs");
    }
}

void PhotoThumbnailProvider::setCacheDir(const QString& dir) {
    QMutexLocker lock(&mutex_);
    cacheDir_ = dir;
}

void PhotoThumbnailProvider::evictPath(const QString& filePath) {
    QMutexLocker lock(&mutex_);
    const QList<QString> keys = memoryCache_.keys();
    for (const QString& k : keys) {
        if (k.startsWith(filePath + QLatin1Char('|'))) {
            memoryCache_.remove(k);
        }
    }
}

void PhotoThumbnailProvider::clearMemoryCache() {
    QMutexLocker lock(&mutex_);
    memoryCache_.clear();
}

QQuickImageResponse* PhotoThumbnailProvider::requestImageResponse(const QString& id, const QSize& requestedSize) {
    const QString decodedPath = QUrl::fromPercentEncoding(id.toUtf8());
    auto* resp = new ThumbnailResponse(decodedPath, requestedSize, cacheDir_, &memoryCache_, &mutex_);
    QThreadPool::globalInstance()->start(resp);
    return resp;
}

} // namespace os::photos
