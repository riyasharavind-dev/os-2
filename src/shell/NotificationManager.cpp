#include "NotificationManager.hpp"
#include "os/common/Logger.hpp"

#include <QDateTime>
#include <QVariantMap>

namespace os::shell {

NotificationManager::NotificationManager(QObject* parent)
    : QObject(parent) {
    hideTimer_.setSingleShot(true);
    hideTimer_.setInterval(5500);
    connect(&hideTimer_, &QTimer::timeout, this, &NotificationManager::advanceIslandQueue);

    relativeTimeTimer_.setInterval(30000);
    connect(&relativeTimeTimer_, &QTimer::timeout, this, &NotificationManager::rebuildHistoryVariant);
    relativeTimeTimer_.start();
}

void NotificationManager::notify(const QString& title,
                                 const QString& message,
                                 const QString& source) {
    notifyWithAction(title, message, source, QString(), QString());
}

void NotificationManager::notifyWithAction(const QString& title,
                                           const QString& message,
                                           const QString& source,
                                           const QString& actionType,
                                           const QString& actionTarget) {
    const QString cleanTitle = title.trimmed();
    const QString cleanMessage = message.trimmed();
    const QString cleanSource = source.trimmed();

    if (cleanTitle.isEmpty() && cleanMessage.isEmpty()) {
        return;
    }

    NotificationItem item;
    item.id = nextId_++;
    item.title = cleanTitle;
    item.message = cleanMessage;
    item.source = cleanSource.isEmpty() ? QStringLiteral("SYSTEM") : cleanSource;
    item.actionType = actionType.trimmed();
    item.actionTarget = actionTarget.trimmed();
    item.timestampMs = QDateTime::currentMSecsSinceEpoch();
    item.read = false;

    common::Logger::info("NotificationManager",
                         "Notification #" + std::to_string(item.id) + " [" +
                         item.source.toStdString() + "]: " + item.title.toStdString());

    history_.push_front(item);
    if (history_.size() > 50) {
        history_.pop_back();
    }
    rebuildHistoryVariant();

    if (doNotDisturb_) {
        common::Logger::info("NotificationManager",
                             "Visible notification suppressed by Do Not Disturb: " +
                             item.title.toStdString());
        return;
    }

    // Queue for Island if not identical to currently visible or last queued item
    const bool dupActive = hasActiveIsland_ &&
                           activeIsland_.source == item.source &&
                           activeIsland_.title == item.title &&
                           activeIsland_.message == item.message;
    const bool dupBack = !islandQueue_.empty() &&
                         islandQueue_.back().source == item.source &&
                         islandQueue_.back().title == item.title &&
                         islandQueue_.back().message == item.message;
    if (!dupActive && !dupBack) {
        islandQueue_.push_back(item);
        if (!hasActiveIsland_) {
            advanceIslandQueue();
        }
    }
}

void NotificationManager::setDoNotDisturb(bool enabled) {
    if (doNotDisturb_ == enabled) {
        return;
    }
    doNotDisturb_ = enabled;
    if (doNotDisturb_) {
        islandQueue_.clear();
        if (hasActiveIsland_) {
            hasActiveIsland_ = false;
            activeIsland_ = NotificationItem{};
            hideTimer_.stop();
            emit islandChanged();
        }
    }
    emit doNotDisturbChanged();
}

void NotificationManager::advanceIslandQueue() {
    if (islandQueue_.empty()) {
        if (hasActiveIsland_) {
            hasActiveIsland_ = false;
            activeIsland_ = NotificationItem{};
            hideTimer_.stop();
            emit islandChanged();
        }
        return;
    }

    activeIsland_ = islandQueue_.front();
    islandQueue_.pop_front();
    hasActiveIsland_ = true;
    hideTimer_.start();
    emit islandChanged();
}

void NotificationManager::dismissNotification(quint64 id) {
    for (auto it = history_.begin(); it != history_.end(); ++it) {
        if (it->id == id) {
            history_.erase(it);
            break;
        }
    }
    for (auto it = islandQueue_.begin(); it != islandQueue_.end(); ++it) {
        if (it->id == id) {
            islandQueue_.erase(it);
            break;
        }
    }
    if (hasActiveIsland_ && activeIsland_.id == id) {
        advanceIslandQueue();
    }
    rebuildHistoryVariant();
}

void NotificationManager::clearAll() {
    history_.clear();
    islandQueue_.clear();
    clear();
    rebuildHistoryVariant();
}

void NotificationManager::markRead(quint64 id) {
    bool changed = false;
    for (auto& item : history_) {
        if (item.id == id && !item.read) {
            item.read = true;
            changed = true;
            break;
        }
    }
    if (changed) {
        rebuildHistoryVariant();
    }
}

void NotificationManager::openNotification(quint64 id) {
    QString actionType;
    QString actionTarget;
    bool found = false;

    for (auto& item : history_) {
        if (item.id == id) {
            item.read = true;
            actionType = item.actionType;
            actionTarget = item.actionTarget;
            found = true;
            break;
        }
    }

    if (found) {
        rebuildHistoryVariant();
        if (hasActiveIsland_ && activeIsland_.id == id) {
            advanceIslandQueue();
        }
        if (!actionType.isEmpty()) {
            emit navigateRequested(actionType, actionTarget);
        }
    }
}

void NotificationManager::clear() {
    if (!hasActiveIsland_) {
        return;
    }
    hideTimer_.stop();
    hasActiveIsland_ = false;
    activeIsland_ = NotificationItem{};
    emit islandChanged();
}

QString NotificationManager::formatRelativeTime(qint64 timestampMs, qint64 nowMs) {
    const qint64 diffSec = qMax<qint64>(0, (nowMs - timestampMs) / 1000);
    if (diffSec < 60) {
        return QStringLiteral("Just now");
    }
    const qint64 mins = diffSec / 60;
    if (mins < 60) {
        return QString::number(mins) + QStringLiteral("m ago");
    }
    const qint64 hours = mins / 60;
    if (hours < 24) {
        return QString::number(hours) + QStringLiteral("h ago");
    }
    return QDateTime::fromMSecsSinceEpoch(timestampMs).toString(QStringLiteral("MMM d"));
}

void NotificationManager::rebuildHistoryVariant() {
    const qint64 nowMs = QDateTime::currentMSecsSinceEpoch();
    QVariantList nextList;
    int unread = 0;

    for (const auto& item : history_) {
        if (!item.read) {
            ++unread;
        }
        QVariantMap map;
        map.insert(QStringLiteral("id"), QVariant::fromValue(item.id));
        map.insert(QStringLiteral("title"), item.title);
        map.insert(QStringLiteral("message"), item.message);
        map.insert(QStringLiteral("source"), item.source);
        map.insert(QStringLiteral("actionType"), item.actionType);
        map.insert(QStringLiteral("actionTarget"), item.actionTarget);
        map.insert(QStringLiteral("timeText"), formatRelativeTime(item.timestampMs, nowMs));
        map.insert(QStringLiteral("read"), item.read);
        nextList.append(map);
    }

    historyVariant_ = nextList;
    unreadCount_ = unread;
    emit historyChanged();
}

} // namespace os::shell
