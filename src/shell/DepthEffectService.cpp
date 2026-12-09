#include "DepthEffectService.hpp"

namespace os::shell {

DepthEffectService::DepthEffectService(QObject* parent)
    : QObject(parent),
      statusText_(QStringLiteral("Depth Effect disabled")) {}

void DepthEffectService::processWallpaper(const QString& wallpaperUrl, bool enabled) {
    if (!enabled) {
        statusText_ = QStringLiteral("Depth Effect disabled");
    } else if (wallpaperUrl.isEmpty()) {
        statusText_ = QStringLiteral("No wallpaper selected");
    } else {
        statusText_ = QStringLiteral(
            "Unavailable: this build has no semantic subject-segmentation backend. "
            "The original wallpaper is shown without a depth layer.");
    }
    emit stateChanged();
}

} // namespace os::shell
