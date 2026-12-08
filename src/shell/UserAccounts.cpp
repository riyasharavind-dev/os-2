#include "UserAccounts.hpp"

#include <QFile>
#include <QFileInfo>
#include <QSet>
#include <QTextStream>
#include <QVariantMap>
#include <pwd.h>

namespace os::shell {

namespace {
constexpr const char* kLastUserFile = "/etc/os/last-user";
} // namespace

UserAccounts::UserAccounts(QObject* parent)
    : QObject(parent) {
    refresh();
}

QString UserAccounts::readLastUsedUser() {
    QFile f(QString::fromLatin1(kLastUserFile));
    if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return QString::fromUtf8(f.readAll()).trimmed();
    }
    return {};
}

void UserAccounts::recordLastUsedUser(const QString& username) {
    if (username.trimmed().isEmpty()) {
        return;
    }
    QFile f(QString::fromLatin1(kLastUserFile));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        f.write(username.trimmed().toUtf8());
        f.write("\n");
        f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner |
                         QFileDevice::ReadGroup | QFileDevice::ReadOther);
    }
}

QString UserAccounts::resolveAvatarUrl(const QString& username, const QString& homeDir) {
    const QStringList candidates = {
        QStringLiteral("/var/lib/AccountsService/icons/") + username,
        homeDir + QStringLiteral("/.face"),
        homeDir + QStringLiteral("/.face.icon")
    };
    for (const QString& path : candidates) {
        QFileInfo fi(path);
        if (fi.exists() && fi.isReadable() && fi.size() > 0) {
            return QStringLiteral("file://") + fi.absoluteFilePath();
        }
    }
    return {};
}

void UserAccounts::refresh() {
    lastUsedUsername_ = readLastUsedUser();
    QVariantList discovered;
    QSet<QString> seen;

    setpwent();
    struct passwd* pw = nullptr;
    while ((pw = getpwent()) != nullptr) {
        if (pw->pw_uid < 1000 || pw->pw_uid == 65534) {
            continue;
        }
        const QString shell = pw->pw_shell ? QString::fromUtf8(pw->pw_shell) : QString();
        if (shell.endsWith(QStringLiteral("/nologin")) ||
            shell.endsWith(QStringLiteral("/false")) ||
            shell.isEmpty()) {
            continue;
        }

        const QString username = pw->pw_name ? QString::fromUtf8(pw->pw_name) : QString();
        if (username.isEmpty() || seen.contains(username)) {
            continue;
        }
        seen.insert(username);

        const QString gecos = pw->pw_gecos ? QString::fromUtf8(pw->pw_gecos) : QString();
        QString displayName = gecos.section(',', 0, 0).trimmed();
        if (displayName.isEmpty()) {
            displayName = username;
        }

        const QString homeDir = pw->pw_dir ? QString::fromUtf8(pw->pw_dir) : QStringLiteral("/");

        QVariantMap item;
        item.insert(QStringLiteral("username"), username);
        item.insert(QStringLiteral("displayName"), displayName);
        item.insert(QStringLiteral("avatarUrl"), resolveAvatarUrl(username, homeDir));
        item.insert(QStringLiteral("uid"), static_cast<qulonglong>(pw->pw_uid));

        if (username == lastUsedUsername_) {
            discovered.prepend(item);
        } else {
            discovered.append(item);
        }
    }
    endpwent();

    if (lastUsedUsername_.isEmpty() && !discovered.isEmpty()) {
        lastUsedUsername_ = discovered.first().toMap().value(QStringLiteral("username")).toString();
    }

    if (accounts_ != discovered) {
        accounts_ = discovered;
        emit accountsChanged();
    }
}

} // namespace os::shell
