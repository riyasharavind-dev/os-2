#include "StorageMonitor.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QVariantMap>

#include <unistd.h>

namespace os::shell {

namespace {

QString formatBytes(qint64 bytes) {
    if (bytes < 0) {
        return QStringLiteral("0 B");
    }
    const double kb = 1024.0;
    const double mb = kb * 1024.0;
    const double gb = mb * 1024.0;
    const double tb = gb * 1024.0;

    if (bytes >= tb) {
        return QString::number(bytes / tb, 'f', 1) + QStringLiteral(" TB");
    }
    if (bytes >= gb) {
        return QString::number(bytes / gb, 'f', 1) + QStringLiteral(" GB");
    }
    if (bytes >= mb) {
        return QString::number(bytes / mb, 'f', 1) + QStringLiteral(" MB");
    }
    if (bytes >= kb) {
        return QString::number(bytes / kb, 'f', 0) + QStringLiteral(" KB");
    }
    return QString::number(bytes) + QStringLiteral(" B");
}

bool isPseudoFilesystem(const QString& fsType, const QString& rootPath) {
    static const QSet<QString> ignoredFs = {
        QStringLiteral("tmpfs"),      QStringLiteral("devtmpfs"),
        QStringLiteral("proc"),       QStringLiteral("sysfs"),
        QStringLiteral("cgroup"),     QStringLiteral("cgroup2"),
        QStringLiteral("overlay"),    QStringLiteral("squashfs"),
        QStringLiteral("ramfs"),      QStringLiteral("efivarfs"),
        QStringLiteral("devpts"),     QStringLiteral("securityfs"),
        QStringLiteral("pstore"),     QStringLiteral("bpf"),
        QStringLiteral("tracefs"),    QStringLiteral("debugfs"),
        QStringLiteral("hugetlbfs"),  QStringLiteral("mqueue"),
        QStringLiteral("fusectl"),    QStringLiteral("configfs"),
        QStringLiteral("autofs"),     QStringLiteral("rpc_pipefs")
    };
    if (ignoredFs.contains(fsType.toLower())) {
        return true;
    }
    if (rootPath.startsWith(QStringLiteral("/snap/")) ||
        rootPath.startsWith(QStringLiteral("/boot"))) {
        return true;
    }
    return false;
}

bool checkRemovableDevice(const QByteArray& deviceBytes, const QString& rootPath) {
    if (rootPath.startsWith(QStringLiteral("/media/")) ||
        rootPath.startsWith(QStringLiteral("/run/media/"))) {
        return true;
    }
    const QString dev = QString::fromUtf8(deviceBytes);
    if (!dev.startsWith(QStringLiteral("/dev/"))) {
        return false;
    }
    QString base = QFileInfo(dev).fileName();
    while (!base.isEmpty() && base.back().isDigit()) {
        base.chop(1);
    }
    if (base.endsWith('p') && base.startsWith(QStringLiteral("nvme"))) {
        base.chop(1);
    }
    QFile remFile(QStringLiteral("/sys/block/") + base + QStringLiteral("/removable"));
    if (remFile.open(QIODevice::ReadOnly)) {
        return remFile.readAll().trimmed() == "1";
    }
    return false;
}

QString friendlyVolumeName(const QStorageInfo& vol, bool removable) {
    const QString label = vol.name().trimmed();
    if (!label.isEmpty()) {
        return label;
    }
    const QString root = vol.rootPath();
    if (root == QStringLiteral("/")) {
        return QStringLiteral("System Disk");
    }
    if (root == QStringLiteral("/home")) {
        return QStringLiteral("Home Volume");
    }
    const QString folderName = QFileInfo(root).fileName();
    if (!folderName.isEmpty()) {
        return folderName;
    }
    return removable ? QStringLiteral("USB Drive") : QStringLiteral("Local Partition");
}

} // namespace

StorageMonitor::StorageMonitor(QObject* parent)
    : QObject(parent) {
    for (const QString& mountDir : {QStringLiteral("/media"), QStringLiteral("/run/media"), QStringLiteral("/mnt")}) {
        if (QDir(mountDir).exists()) {
            watcher_.addPath(mountDir);
        }
    }
    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, [this](const QString&) {
        refresh();
    });

    pollTimer_.setInterval(3000);
    connect(&pollTimer_, &QTimer::timeout, this, &StorageMonitor::refresh);
    pollTimer_.start();

    refresh();
}

void StorageMonitor::refresh() {
    QVariantList nextVolumes;
    QSet<QString> seenRoots;

    for (const QStorageInfo& vol : QStorageInfo::mountedVolumes()) {
        if (!vol.isValid() || !vol.isReady()) {
            continue;
        }
        const QString rootPath = vol.rootPath();
        if (seenRoots.contains(rootPath)) {
            continue;
        }
        const QString fsType = QString::fromUtf8(vol.fileSystemType());
        if (isPseudoFilesystem(fsType, rootPath)) {
            continue;
        }
        const qint64 totalBytes = vol.bytesTotal();
        if (totalBytes <= 0) {
            continue;
        }
        if (!QFileInfo(rootPath).isReadable()) {
            continue;
        }

        seenRoots.insert(rootPath);
        const qint64 freeBytes = qMax<qint64>(0, vol.bytesAvailable());
        const qint64 usedBytes = qMax<qint64>(0, totalBytes - freeBytes);
        const double ratio = static_cast<double>(usedBytes) / static_cast<double>(totalBytes);
        const bool removable = checkRemovableDevice(vol.device(), rootPath);

        QVariantMap item;
        item.insert(QStringLiteral("label"), friendlyVolumeName(vol, removable));
        item.insert(QStringLiteral("rootPath"), rootPath);
        item.insert(QStringLiteral("devicePath"), QString::fromUtf8(vol.device()));
        item.insert(QStringLiteral("fileSystem"), fsType);
        item.insert(QStringLiteral("totalText"), formatBytes(totalBytes));
        item.insert(QStringLiteral("usedText"), formatBytes(usedBytes));
        item.insert(QStringLiteral("freeText"), formatBytes(freeBytes));
        item.insert(QStringLiteral("usageRatio"), qBound(0.0, ratio, 1.0));
        item.insert(QStringLiteral("isRemovable"), removable);
        nextVolumes.append(item);
    }

    if (volumes_ != nextVolumes) {
        volumes_ = nextVolumes;
        emit volumesChanged();
    }
}

bool StorageMonitor::ejectVolume(const QString& rootPath) {
    lastError_.clear();
    lastStatus_.clear();

    if (rootPath.isEmpty() || rootPath == QStringLiteral("/")) {
        lastError_ = QStringLiteral("System root partition cannot be ejected.");
        emit operationStatusChanged();
        return false;
    }

    QStorageInfo targetInfo(rootPath);
    if (!targetInfo.isValid() || !targetInfo.isReady()) {
        lastError_ = QStringLiteral("Device is unavailable or already ejected.");
        emit operationStatusChanged();
        refresh();
        return false;
    }

    const QString devPath = QString::fromUtf8(targetInfo.device());
    ::sync();

    // Prefer udisksctl for unprivileged safe unmount + power-off when available
    const QString udisksctl = QStandardPaths::findExecutable(QStringLiteral("udisksctl"));
    if (!udisksctl.isEmpty() && devPath.startsWith(QStringLiteral("/dev/"))) {
        QProcess proc;
        proc.start(udisksctl, {QStringLiteral("unmount"), QStringLiteral("-b"), devPath});
        if (proc.waitForFinished(8000) && proc.exitCode() == 0) {
            lastStatus_ = QStringLiteral("Drive safely ejected.");
            emit operationStatusChanged();
            refresh();
            return true;
        }
    }

    QProcess umountProc;
    umountProc.start(QStringLiteral("umount"), {rootPath});
    if (umountProc.waitForFinished(8000) && umountProc.exitCode() == 0) {
        lastStatus_ = QStringLiteral("Drive safely ejected.");
        emit operationStatusChanged();
        refresh();
        return true;
    }

    const QString errOut = QString::fromUtf8(umountProc.readAllStandardError()).trimmed();
    lastError_ = errOut.isEmpty()
                     ? QStringLiteral("Failed to eject device (device may be busy or require permissions).")
                     : errOut;
    emit operationStatusChanged();
    return false;
}

} // namespace os::shell
