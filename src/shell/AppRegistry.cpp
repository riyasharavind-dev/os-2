#include "AppRegistry.hpp"
#include "os/common/Logger.hpp"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>
#include <QVariantMap>
#include <algorithm>

namespace os::shell {

namespace {

QStringList applicationDirectories() {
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

QString resolveIconUrl(const QString& iconName) {
    if (iconName.isEmpty()) {
        return {};
    }
    if (iconName.startsWith('/')) {
        return QFileInfo::exists(iconName) ? (QStringLiteral("file://") + iconName) : QString();
    }

    const QStringList searchDirs = {
        QStringLiteral("/usr/share/pixmaps"),
        QStringLiteral("/usr/share/icons/hicolor/48x48/apps"),
        QStringLiteral("/usr/share/icons/hicolor/64x64/apps"),
        QStringLiteral("/usr/share/icons/hicolor/128x128/apps"),
        QStringLiteral("/usr/share/icons/hicolor/256x256/apps"),
        QStringLiteral("/usr/share/icons/hicolor/32x32/apps")
    };
    const QStringList exts = {QStringLiteral(".png"), QStringLiteral(".jpg"), QString()};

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

} // namespace

AppRegistry::AppRegistry(QObject* parent)
    : QObject(parent) {
    setupWatcher();
    refresh();
}

void AppRegistry::setupWatcher() {
    for (const QString& dirPath : applicationDirectories()) {
        if (QDir(dirPath).exists()) {
            watcher_.addPath(dirPath);
        }
    }
    connect(&watcher_, &QFileSystemWatcher::directoryChanged, this, [this](const QString&) {
        refresh();
    });
}

void AppRegistry::refresh() {
    QSet<QString> seenNames;
    QList<QVariantMap> entries;

    for (const QString& dirPath : applicationDirectories()) {
        QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        if (!watcher_.directories().contains(dirPath)) {
            watcher_.addPath(dirPath);
        }

        const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files);
        for (const QString& fileName : files) {
            QFile file(dir.filePath(fileName));
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
                continue;
            }

            QTextStream in(&file);
            bool inDesktopEntry = false;
            bool isApp = false;
            bool hidden = false;
            bool terminalOnly = false;
            QString name;
            QString icon;
            QString execLine;
            QString tryExec;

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
                } else if (key == QStringLiteral("Icon") && icon.isEmpty()) {
                    icon = val;
                } else if (key == QStringLiteral("Exec") && execLine.isEmpty()) {
                    execLine = val;
                } else if (key == QStringLiteral("TryExec") && tryExec.isEmpty()) {
                    tryExec = val;
                }
            }

            if (!isApp || hidden || name.isEmpty() || execLine.isEmpty()) {
                continue;
            }
            if (!tryExec.isEmpty() && !executableExists(tryExec)) {
                continue;
            }

            const QStringList parsedArgs = parseExecArguments(execLine);
            if (parsedArgs.isEmpty() || !executableExists(parsedArgs.first())) {
                continue;
            }
            // Skip CLI-only tools when no terminal emulator is running, unless explicitly GUI
            if (terminalOnly) {
                continue;
            }
            if (seenNames.contains(name)) {
                continue;
            }

            seenNames.insert(name);
            QVariantMap item;
            item.insert(QStringLiteral("name"), name);
            item.insert(QStringLiteral("iconUrl"), resolveIconUrl(icon));
            item.insert(QStringLiteral("exec"), execLine);
            entries.append(item);
        }
    }

    std::sort(entries.begin(), entries.end(), [](const QVariantMap& a, const QVariantMap& b) {
        return a.value(QStringLiteral("name")).toString().compare(
                   b.value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
    });

    QVariantList nextApps;
    for (const auto& entry : entries) {
        nextApps.append(entry);
    }

    if (apps_ != nextApps) {
        apps_ = nextApps;
        emit appsChanged();
    }
}

bool AppRegistry::launch(const QString& execCommand) const {
    const QStringList args = parseExecArguments(execCommand);
    if (args.isEmpty()) {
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

} // namespace os::shell
