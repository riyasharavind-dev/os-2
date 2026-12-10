#include "AppRegistry.hpp"
#include "os/common/Logger.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>
#include <algorithm>

namespace os::shell {

namespace {

QStringList parseExecArguments(const QString& execLine) {
    QStringList args;
    QString current;
    bool inSingle = false;
    bool inDouble = false;
    bool escaped = false;

    for (int i = 0; i < execLine.size(); ++i) {
        const QChar ch = execLine.at(i);
        if (escaped) {
            current.append(ch);
            escaped = false;
            continue;
        }
        if (ch == '\\' && !inSingle) {
            escaped = true;
            continue;
        }
        if (ch == '\'' && !inDouble) {
            inSingle = !inSingle;
            continue;
        }
        if (ch == '"' && !inSingle) {
            inDouble = !inDouble;
            continue;
        }
        if (ch.isSpace() && !inSingle && !inDouble) {
            if (!current.isEmpty()) {
                args.append(current);
                current.clear();
            }
            continue;
        }
        current.append(ch);
    }
    if (!current.isEmpty()) {
        args.append(current);
    }

    // Strip freedesktop field codes (%f, %F, %u, %U, %i, %c, %k, etc.)
    QStringList cleaned;
    for (const QString& arg : args) {
        if (arg.startsWith('%') && arg.size() == 2) {
            continue;
        }
        cleaned.append(arg);
    }
    return cleaned;
}

bool executableExists(const QString& program) {
    if (program.isEmpty()) {
        return false;
    }
    if (program.contains('/')) {
        QFileInfo fi(program);
        return fi.exists() && fi.isExecutable();
    }
    return !QStandardPaths::findExecutable(program).isEmpty();
}

QString resolveIconUrl(const QString& iconName) {
    if (iconName.isEmpty()) {
        return {};
    }
    if (iconName.startsWith('/')) {
        return QFileInfo::exists(iconName) ? (QStringLiteral("file://") + iconName) : QString();
    }

    const QStringList searchDirs = {
        QStringLiteral("/usr/share/os/assets"),
        QStringLiteral("/usr/share/pixmaps"),
        QStringLiteral("/usr/share/icons/hicolor/64x64/apps"),
        QStringLiteral("/usr/share/icons/hicolor/128x128/apps"),
        QStringLiteral("/usr/share/icons/hicolor/48x48/apps"),
        QStringLiteral("/usr/share/icons/hicolor/256x256/apps"),
        QStringLiteral("/usr/share/icons/hicolor/32x32/apps")
    };
    const QStringList exts = {QStringLiteral(".png"), QStringLiteral(".jpg"), QStringLiteral(".xpm"), QString()};

    for (const QString& dir : searchDirs) {
        for (const QString& ext : exts) {
            const QString candidate = dir + QLatin1Char('/') + iconName + ext;
            if (QFileInfo::exists(candidate)) {
                return QStringLiteral("file://") + candidate;
            }
        }
    }
    return {};
}

class LinuxDesktopAppBackend final : public IAppDiscoveryBackend {
public:
    QStringList watchedDirectories() const override {
        QStringList dirs = {
            QStringLiteral("/usr/share/applications"),
            QStringLiteral("/usr/local/share/applications")
        };
        const QString home = QDir::homePath();
        if (!home.isEmpty()) {
            dirs.append(home + QStringLiteral("/.local/share/applications"));
        }
        return dirs;
    }

    std::vector<AppEntry> discover() const override {
        std::vector<AppEntry> entries;
        QSet<QString> seenNames;

        for (const QString& dirPath : watchedDirectories()) {
            QDir dir(dirPath);
            if (!dir.exists()) {
                continue;
            }
            const bool isSystemDir = dirPath.startsWith(QStringLiteral("/usr/"));
            const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files);
            for (const QString& fileName : files) {
                const QString fullPath = dir.filePath(fileName);
                QFile file(fullPath);
                if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
                    continue;
                }

                QTextStream in(&file);
                bool inDesktopEntry = false;
                bool isApp = false;
                bool hidden = false;
                bool terminalOnly = false;
                QString name;
                QString comment;
                QString categories;
                QString icon;
                QString execLine;
                QString tryExec;
                QString internalId;
                QString onlyShowIn;
                QString notShowIn;

                while (!in.atEnd()) {
                    const QString line = in.readLine().trimmed();
                    if (line.isEmpty() || line.startsWith('#')) {
                        continue;
                    }
                    if (line.startsWith('[')) {
                        inDesktopEntry = (line == QStringLiteral("[Desktop Entry]"));
                        continue;
                    }
                    if (!inDesktopEntry) {
                        continue;
                    }
                    const int eq = line.indexOf('=');
                    if (eq <= 0) {
                        continue;
                    }
                    const QString key = line.left(eq).trimmed();
                    const QString val = line.mid(eq + 1).trimmed();

                    if (key == QStringLiteral("Type")) {
                        isApp = (val == QStringLiteral("Application"));
                    } else if (key == QStringLiteral("NoDisplay") || key == QStringLiteral("Hidden")) {
                        if (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0) {
                            hidden = true;
                        }
                    } else if (key == QStringLiteral("Terminal")) {
                        if (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0) {
                            terminalOnly = true;
                        }
                    } else if (key == QStringLiteral("Name") && name.isEmpty()) {
                        name = val;
                    } else if (key == QStringLiteral("Comment") && comment.isEmpty()) {
                        comment = val;
                    } else if (key == QStringLiteral("Categories") && categories.isEmpty()) {
                        categories = val;
                    } else if (key == QStringLiteral("Icon") && icon.isEmpty()) {
                        icon = val;
                    } else if (key == QStringLiteral("Exec") && execLine.isEmpty()) {
                        execLine = val;
                    } else if (key == QStringLiteral("TryExec") && tryExec.isEmpty()) {
                        tryExec = val;
                    } else if (key == QStringLiteral("OnlyShowIn") && onlyShowIn.isEmpty()) {
                        onlyShowIn = val;
                    } else if (key == QStringLiteral("NotShowIn") && notShowIn.isEmpty()) {
                        notShowIn = val;
                    } else if (key == QStringLiteral("X-OS-Internal") && isSystemDir) {
                        internalId = val;
                    }
                }

                if (!onlyShowIn.isEmpty()) {
                    const QStringList allowed = onlyShowIn.split(';', Qt::SkipEmptyParts);
                    if (!allowed.contains(QStringLiteral("OS"), Qt::CaseInsensitive) &&
                        !allowed.contains(QStringLiteral("X-OS"), Qt::CaseInsensitive)) {
                        continue;
                    }
                }
                if (!notShowIn.isEmpty()) {
                    const QStringList excluded = notShowIn.split(';', Qt::SkipEmptyParts);
                    if (excluded.contains(QStringLiteral("OS"), Qt::CaseInsensitive) ||
                        excluded.contains(QStringLiteral("X-OS"), Qt::CaseInsensitive)) {
                        continue;
                    }
                }

                if (!isApp || hidden || terminalOnly || name.isEmpty()) {
                    continue;
                }
                if (internalId.isEmpty()) {
                    if (execLine.isEmpty()) {
                        continue;
                    }
                    if (!tryExec.isEmpty() && !executableExists(tryExec)) {
                        continue;
                    }
                    const QStringList parsedArgs = parseExecArguments(execLine);
                    if (parsedArgs.isEmpty() || !executableExists(parsedArgs.first())) {
                        continue;
                    }
                }
                if (seenNames.contains(name)) {
                    continue;
                }

                seenNames.insert(name);
                AppEntry entry;
                entry.id = fileName;
                entry.name = name;
                entry.description = comment;
                entry.categories = categories;
                entry.iconUrl = resolveIconUrl(icon);
                entry.execCommand = execLine;
                entry.internalId = internalId;
                entry.registrationPath = fullPath;
                entries.push_back(std::move(entry));
            }
        }

        std::sort(entries.begin(), entries.end(), [](const AppEntry& a, const AppEntry& b) {
            return a.name.compare(b.name, Qt::CaseInsensitive) < 0;
        });

        return entries;
    }
};

} // namespace

AppRegistry::AppRegistry(QObject* parent)
    : QObject(parent),
      backend_(std::make_unique<LinuxDesktopAppBackend>()) {
    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, [this](const QString&) {
        refresh();
    });
    connect(&watcher_, &QFileSystemWatcher::fileChanged, this, [this](const QString&) {
        refresh();
    });

    // Lightweight periodic refresh fallback if a watched directory is created later
    fallbackTimer_.setInterval(15000);
    connect(&fallbackTimer_, &QTimer::timeout, this, &AppRegistry::refresh);
    fallbackTimer_.start();

    refresh();
}

void AppRegistry::syncWatcher(const std::vector<AppEntry>& entries) {
    QSet<QString> targetDirs;
    for (const QString& dirPath : backend_->watchedDirectories()) {
        if (QDir(dirPath).exists()) {
            targetDirs.insert(dirPath);
        }
    }
    const QStringList currentDirs = watcher_.directories();
    for (const QString& d : currentDirs) {
        if (!targetDirs.contains(d)) {
            watcher_.removePath(d);
        }
    }
    for (const QString& d : targetDirs) {
        if (!currentDirs.contains(d)) {
            watcher_.addPath(d);
        }
    }

    QSet<QString> targetFiles;
    for (const AppEntry& e : entries) {
        if (!e.registrationPath.isEmpty() && QFileInfo::exists(e.registrationPath)) {
            targetFiles.insert(e.registrationPath);
        }
    }
    const QStringList currentFiles = watcher_.files();
    for (const QString& f : currentFiles) {
        if (!targetFiles.contains(f)) {
            watcher_.removePath(f);
        }
    }
    for (const QString& f : targetFiles) {
        if (!currentFiles.contains(f)) {
            watcher_.addPath(f);
        }
    }
}

void AppRegistry::refresh() {
    const std::vector<AppEntry> discovered = backend_->discover();
    syncWatcher(discovered);

    QVariantList nextApps;
    nextApps.reserve(static_cast<int>(discovered.size()));
    for (const AppEntry& e : discovered) {
        QVariantMap item;
        item.insert(QStringLiteral("id"), e.id);
        item.insert(QStringLiteral("name"), e.name);
        item.insert(QStringLiteral("description"), e.description);
        item.insert(QStringLiteral("categories"), e.categories);
        item.insert(QStringLiteral("iconUrl"), e.iconUrl);
        item.insert(QStringLiteral("exec"), e.execCommand);
        item.insert(QStringLiteral("internalId"), e.internalId);
        nextApps.append(item);
    }

    if (apps_ != nextApps) {
        apps_ = nextApps;
        emit appsChanged();
    }
}

bool AppRegistry::launch(const QString& execCommand) const {
    const QStringList args = parseExecArguments(execCommand);
    if (args.isEmpty() || !executableExists(args.first())) {
        common::Logger::warn("AppRegistry",
                             "Refused to launch invalid or missing executable: " +
                             execCommand.toStdString());
        return false;
    }

    const QString program = args.first();
    const QStringList progArgs = args.mid(1);
    const bool started = QProcess::startDetached(program, progArgs);
    if (!started) {
        common::Logger::warn("AppRegistry",
                             "Failed to launch application: " + execCommand.toStdString());
    } else {
        common::Logger::info("AppRegistry",
                             "Launched application: " + program.toStdString());
    }
    return started;
}

bool AppRegistry::launchEntry(const QVariantMap& entry) {
    const QString internalId = entry.value(QStringLiteral("internalId")).toString();
    const QString name = entry.value(QStringLiteral("name")).toString();
    if (internalId == QStringLiteral("settings") ||
        name.compare(QStringLiteral("Settings"), Qt::CaseInsensitive) == 0) {
        common::Logger::info(
            "AppRegistry",
            QStringLiteral("Settings launch request received (internalId='%1', exec='%2')")
                .arg(internalId, entry.value(QStringLiteral("exec")).toString())
                .toStdString());
    }
    if (!internalId.isEmpty()) {
        emit internalAppRequested(internalId);
        return true;
    }
    return launch(entry.value(QStringLiteral("exec")).toString());
}

QString AppRegistry::iconUrlForApp(const QString& appId) const {
    for (const QVariant& v : apps_) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("internalId")).toString() == appId ||
            m.value(QStringLiteral("id")).toString() == appId ||
            m.value(QStringLiteral("name")).toString().compare(appId, Qt::CaseInsensitive) == 0) {
            return m.value(QStringLiteral("iconUrl")).toString();
        }
    }
    return {};
}

} // namespace os::shell
