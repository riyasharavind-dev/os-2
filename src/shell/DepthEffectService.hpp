#pragma once

#include <QObject>
#include <QString>

namespace os::shell {

/**
 * @brief Reports whether semantic Lock Screen subject segmentation is available.
 *
 * This build has no semantic segmentation backend, so the service deliberately
 * leaves the original wallpaper untouched and reports a graceful fallback.
 */
class DepthEffectService : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool processing READ processing NOTIFY stateChanged)
    Q_PROPERTY(bool supported READ supported NOTIFY stateChanged)
    Q_PROPERTY(QString foregroundUrl READ foregroundUrl NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)

public:
    explicit DepthEffectService(QObject* parent = nullptr);

    bool processing() const { return false; }
    bool supported() const { return false; }
    QString foregroundUrl() const { return {}; }
    QString statusText() const { return statusText_; }

    void processWallpaper(const QString& wallpaperUrl, bool enabled);

signals:
    void stateChanged();

private:
    QString statusText_;
};

} // namespace os::shell
