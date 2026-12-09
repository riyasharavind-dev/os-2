#pragma once

#include <QCache>
#include <QImage>
#include <QMutex>
#include <QQuickAsyncImageProvider>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

namespace os::photos {

struct PhotoMetadata {
    QString filePath;
    QString fileName;
    QString format;
    int width = 0;
    int height = 0;
    qint64 fileSizeBytes = 0;
    qint64 modifiedMs = 0;
    bool animated = false;
    bool decodable = false;
    QString errorText;
};

/**
 * @brief Modular image decoder & runtime format capability detector.
 *
 * Queries Qt image format plugins at runtime so unsupported formats are reported
 * honestly rather than falsely advertised.
 */
class PhotoDecoder {
public:
    static QStringList knownExtensions();
    static QStringList rawExtensions();
    static bool isKnownImageExtension(const QString& ext);
    static bool isKnownImageFile(const QString& filePath);
    static QStringList runtimeSupportedFormats();
    static bool isFormatSupportedAtRuntime(const QString& ext);
    static QVariantList formatAvailabilityReport();

    static PhotoMetadata probeMetadata(const QString& filePath);
    static QImage decodeThumbnail(const QString& filePath, int maxEdge = 360, QString* errorOut = nullptr);
    static QImage decodeFullImage(const QString& filePath, int maxDimension = 4096, QString* errorOut = nullptr);
    static QVariantMap metadataToVariant(const PhotoMetadata& meta);
};

/**
 * @brief Non-blocking QQuickAsyncImageProvider with memory + disk thumbnail caching.
 */
class PhotoThumbnailProvider : public QQuickAsyncImageProvider {
public:
    explicit PhotoThumbnailProvider(const QString& cacheDir = QString());

    void setCacheDir(const QString& dir);
    void evictPath(const QString& filePath);
    void clearMemoryCache();

    QQuickImageResponse* requestImageResponse(const QString& id, const QSize& requestedSize) override;

private:
    QString cacheDir_;
    QMutex mutex_;
    QCache<QString, QImage> memoryCache_;
};

} // namespace os::photos
