#include "AppRegistry.hpp"
#include "AudioManager.hpp"
#include "AuthIpc.hpp"
#include "BatteryMonitor.hpp"
#include "BiometricAuthManager.hpp"
#include "BrowserController.hpp"
#include "ControlCenterController.hpp"
#include "FileIndexService.hpp"
#include "FilesController.hpp"
#include "LockScreenSettings.hpp"
#include "NotificationManager.hpp"
#include "PhotoDecoder.hpp"
#include "PhotoIndexService.hpp"
#include "PhotosController.hpp"
#include "SearchService.hpp"
#include "ShellController.hpp"
#include "StorageMonitor.hpp"
#include "SystemMonitorController.hpp"
#include "UpdateChecker.hpp"
#include "UserAccounts.hpp"
#include "WifiService.hpp"
#include "os/common/Config.hpp"
#include "os/common/Logger.hpp"
#include "os/display/DisplayManager.hpp"
#include "os/session/SessionManager.hpp"
#include "os/wallpaper/WallpaperManager.hpp"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#ifdef OS_HAS_WEBENGINE
#if OS_HAS_WEBENGINE
#include <QtWebEngineQuick>
#endif
#endif
#include <csignal>
#include <cerrno>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace {

volatile sig_atomic_t g_stopRequested = 0;
volatile pid_t g_activeChildPid = -1;

void handleSignal(int sig) {
    g_stopRequested = 1;
    pid_t child = g_activeChildPid;
    if (child > 0) {
        kill(child, sig);
    }
}

std::string resolveConfigPath(const char* envVar, const char* defaultPath) {
    if (const char* overridePath = std::getenv(envVar)) {
        if (*overridePath != '\0') {
            return overridePath;
        }
    }
    return defaultPath;
}

QString resolveAssetUrl(const std::string& filePath, const QString& fallbackQrc) {
    if (!filePath.empty() && access(filePath.c_str(), R_OK) == 0) {
        return QStringLiteral("file://") + QString::fromStdString(filePath);
    }
    return fallbackQrc;
}

int runUiProcess(int argc,
                 char* argv[],
                 const os::common::Config& osConf,
                 const os::display::DisplayManager& displayManager,
                 const QString& initialStage,
                 const QString& initialUsername,
                 int authFd) {
    displayManager.configureQtEnvironment();

#if defined(OS_HAS_WEBENGINE) && OS_HAS_WEBENGINE
    if (!qEnvironmentVariableIsSet("QTWEBENGINE_CHROMIUM_FLAGS")) {
        qputenv("QTWEBENGINE_CHROMIUM_FLAGS",
                "--no-sandbox --disable-gpu-sandbox --disable-dev-shm-usage");
    }
    QtWebEngineQuick::initialize();
#endif

    QGuiApplication app(argc, argv);

    os::shell::ShellConfig shellConfig;
    shellConfig.osName = QString::fromStdString(osConf.getString("os_name", "Project OS"));
    shellConfig.logoUrl = resolveAssetUrl(
        osConf.getString("logo_path", ""),
        QStringLiteral("qrc:/assets/logo.png"));
    shellConfig.bootMinDurationMs = osConf.getInt("boot_min_duration_ms", 1500);
    shellConfig.pamService = QString::fromStdString(osConf.getString("pam_service", "os-login"));
    shellConfig.initialStage = initialStage;
    shellConfig.initialUsername = initialUsername;
    shellConfig.authFd = authFd;

    os::wallpaper::WallpaperManager wallpaperManager;
    wallpaperManager.loadFromConfigFile(
        resolveConfigPath("OS_DESKTOP_CONF_PATH", OS_DEFAULT_DESKTOP_CONF_PATH));

    os::shell::ShellController controller(shellConfig, std::move(wallpaperManager));
    os::shell::AppRegistry appRegistry;
    os::shell::SearchService searchService(&appRegistry);
    os::shell::StorageMonitor storageMonitor;
    os::shell::BatteryMonitor batteryMonitor;
    os::shell::FileIndexService fileIndexService;
    os::shell::FilesController filesController(&storageMonitor, &fileIndexService);
    os::shell::BrowserController browserController(&fileIndexService, &filesController);
    os::shell::NotificationManager notificationManager;
    os::shell::UserAccounts userAccounts;
    os::shell::LockScreenSettings lockScreenSettings;
    os::shell::BiometricAuthManager biometricAuth;
    biometricAuth.setShellController(&controller);
    biometricAuth.setActiveUser(controller.activeUsername());
    QObject::connect(&controller, &os::shell::ShellController::activeUsernameChanged,
                     &biometricAuth, [&biometricAuth, &controller]() {
        biometricAuth.setActiveUser(controller.activeUsername());
    });
    os::shell::UpdateChecker updateChecker(initialStage == QStringLiteral("desktop"));
    updateChecker.setShellController(&controller);
    os::audio::AudioManager audioManager;
    if (initialStage == QStringLiteral("desktop")) {
        audioManager.initializeAsync();
    }
    os::shell::WifiService wifiService;
    os::shell::ControlCenterController controlCenter(
        &controller, &batteryMonitor, &notificationManager, &fileIndexService);
    controlCenter.setWifiService(&wifiService);
    if (initialStage == QStringLiteral("desktop")) {
        QTimer::singleShot(100, &controlCenter, &os::shell::ControlCenterController::refresh);
    }
    os::photos::PhotoIndexService photoIndex;
    auto* photoThumbProvider = new os::photos::PhotoThumbnailProvider();
    os::photos::PhotosController photosController(&photoIndex, photoThumbProvider);
    os::sysmon::SystemMonitorController systemMonitorController;
    systemMonitorController.setAudioManager(&audioManager);
    QObject::connect(&photosController, &os::photos::PhotosController::wallpaperRequested,
                     &controller, [&controller](const QString& path) {
        controller.setDesktopWallpaper(path);
    });
    QObject::connect(&photosController, &os::photos::PhotosController::openFolderRequested,
                     &filesController, [&filesController](const QString& folder) {
        filesController.openPath(folder);
    });
    if (initialStage == QStringLiteral("desktop")) {
        QTimer::singleShot(250, &photoIndex, &os::photos::PhotoIndexService::scanAsync);
    }

    QObject::connect(&updateChecker, &os::shell::UpdateChecker::newUpdateDetected,
                     &notificationManager, [&notificationManager](const QString& commitShort,
                                                                  const QString& commitMessage) {
        const QString details = commitMessage.isEmpty()
                                    ? QStringLiteral("Commit %1 is available.").arg(commitShort)
                                    : QStringLiteral("Commit %1 is available: %2")
                                          .arg(commitShort, commitMessage);
        notificationManager.notifyWithAction(
            QStringLiteral("System Update Available"),
            details,
            QStringLiteral("SYSTEM UPDATE"),
            QStringLiteral("settings"),
            QStringLiteral("update"));
    });

    QObject::connect(&updateChecker, &os::shell::UpdateChecker::updateCompletedAfterReboot,
                     &notificationManager, [&notificationManager, &updateChecker]() {
        notificationManager.notifyWithAction(
            QStringLiteral("OS Update Completed"),
            QStringLiteral("Your OS is now running build %1.")
                .arg(updateChecker.installedCommitShort()),
            QStringLiteral("SYSTEM UPDATE"),
            QStringLiteral("settings"),
            QStringLiteral("update"));
    });

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("photothumb"), photoThumbProvider);
    engine.rootContext()->setContextProperty("shellController", &controller);
    engine.rootContext()->setContextProperty("appRegistry", &appRegistry);
    engine.rootContext()->setContextProperty("searchService", &searchService);
    engine.rootContext()->setContextProperty("storageMonitor", &storageMonitor);
    engine.rootContext()->setContextProperty("batteryMonitor", &batteryMonitor);
    engine.rootContext()->setContextProperty("fileIndexService", &fileIndexService);
    engine.rootContext()->setContextProperty("filesController", &filesController);
    engine.rootContext()->setContextProperty("browserController", &browserController);
    engine.rootContext()->setContextProperty("notificationManager", &notificationManager);
    engine.rootContext()->setContextProperty("userAccounts", &userAccounts);
    engine.rootContext()->setContextProperty("lockScreenSettings", &lockScreenSettings);
    engine.rootContext()->setContextProperty("biometricAuth", &biometricAuth);
    engine.rootContext()->setContextProperty("updateChecker", &updateChecker);
    engine.rootContext()->setContextProperty("audioManager", &audioManager);
    engine.rootContext()->setContextProperty("wifiService", &wifiService);
    engine.rootContext()->setContextProperty("controlCenter", &controlCenter);
    engine.rootContext()->setContextProperty("photoIndexService", &photoIndex);
    engine.rootContext()->setContextProperty("photosController", &photosController);
    engine.rootContext()->setContextProperty("systemMonitorController", &systemMonitorController);

    const QUrl url(QStringLiteral("qrc:/qml/Main.qml"));
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreated,
        &app,
        [url](QObject* obj, const QUrl& objUrl) {
            if (!obj && url == objUrl) {
                os::common::Logger::error("os-shell", "Failed to load qrc:/qml/Main.qml");
                QCoreApplication::exit(1);
            }
        },
        Qt::QueuedConnection);

    engine.load(url);
    return app.exec();
}

int runSupervisor(const char* selfPath,
                  const os::common::Config& osConf,
                  os::display::DisplayManager& displayManager) {
    struct sigaction sa{};
    sa.sa_handler = handleSignal;
    sigemptyset(&sa.sa_mask);
    sigaction(SIGTERM, &sa, nullptr);
    sigaction(SIGINT, &sa, nullptr);

    os::session::SessionManager sessionManager(osConf.getString("pam_service", "os-login"));
    bool skipBoot = false;

    displayManager.activateVt(1);
    displayManager.setVtGraphicsMode(true);

    while (!g_stopRequested) {
        displayManager.activateVt(1);

        int sv[2]{-1, -1};
        if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, sv) != 0) {
            os::common::Logger::error("os-shell", "Failed to create auth socketpair");
            return 1;
        }

        pid_t greeterPid = fork();
        if (greeterPid < 0) {
            close(sv[0]);
            close(sv[1]);
            os::common::Logger::error("os-shell", "Failed to fork greeter process");
            return 1;
        }

        if (greeterPid == 0) {
            close(sv[0]);
            fcntl(sv[1], F_SETFD, 0);
            std::string fdArg = std::to_string(sv[1]);
            std::vector<char*> args;
            args.push_back(const_cast<char*>(selfPath));
            args.push_back(const_cast<char*>("--greeter"));
            args.push_back(const_cast<char*>("--auth-fd"));
            args.push_back(const_cast<char*>(fdArg.c_str()));
            if (skipBoot) {
                args.push_back(const_cast<char*>("--skip-boot"));
            }
            args.push_back(nullptr);
            execv(selfPath, args.data());
            _exit(127);
        }

        close(sv[1]);
        g_activeChildPid = greeterPid;

        // Serve authentication requests from greeter until it exits or closes the socket
        while (!g_stopRequested) {
            std::string username;
            std::string password;
            if (!os::shell::ipc::recvString(sv[0], username) ||
                !os::shell::ipc::recvString(sv[0], password)) {
                os::shell::ipc::wipeString(password);
                break;
            }

            std::string authError;
            bool ok = sessionManager.beginSession(username, password, &authError);
            os::shell::ipc::wipeString(password);

            if (ok) {
                os::shell::ipc::sendString(sv[0], "OK");
                break;
            }
            os::shell::ipc::sendString(
                sv[0], "ERR:" + (authError.empty() ? "Authentication failed." : authError));
        }

        close(sv[0]);
        int greeterStatus = 0;
        waitpid(greeterPid, &greeterStatus, 0);
        g_activeChildPid = -1;

        if (g_stopRequested) {
            sessionManager.endSession();
            break;
        }

        if (!sessionManager.isActive() || !sessionManager.activeUser().has_value()) {
            skipBoot = true;
            sleep(1);
            continue;
        }

        const auto user = *sessionManager.activeUser();
        os::shell::UserAccounts::recordLastUsedUser(QString::fromStdString(user.username));

        std::string devError;
        if (!displayManager.grantDisplayAccess(user.uid, user.gid, &devError)) {
            os::common::Logger::error("os-shell", devError);
            sessionManager.endSession();
            skipBoot = true;
            sleep(1);
            continue;
        }

        int deskSv[2]{-1, -1};
        if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, deskSv) != 0) {
            displayManager.restoreDisplayAccess();
            sessionManager.endSession();
            os::common::Logger::error("os-shell", "Failed to create desktop auth socketpair");
            return 1;
        }

        pid_t desktopPid = fork();
        if (desktopPid < 0) {
            close(deskSv[0]);
            close(deskSv[1]);
            displayManager.restoreDisplayAccess();
            sessionManager.endSession();
            os::common::Logger::error("os-shell", "Failed to fork desktop process");
            return 1;
        }

        if (desktopPid == 0) {
            close(deskSv[0]);
            fcntl(deskSv[1], F_SETFD, 0);
            std::string credError;
            if (!os::session::SessionManager::applyChildProcessCredentials(user, &credError)) {
                os::common::Logger::error("os-shell", "Credential drop failed: " + credError);
                _exit(126);
            }
            std::string deskFdArg = std::to_string(deskSv[1]);
            std::vector<char*> args{
                const_cast<char*>(selfPath),
                const_cast<char*>("--desktop"),
                const_cast<char*>("--user"),
                const_cast<char*>(user.username.c_str()),
                const_cast<char*>("--auth-fd"),
                const_cast<char*>(deskFdArg.c_str()),
                nullptr};
            execv(selfPath, args.data());
            os::common::Logger::error(
                "os-shell",
                "Failed to exec non-root desktop process: " + std::string(std::strerror(errno)));
            _exit(127);
        }

        close(deskSv[1]);
        g_activeChildPid = desktopPid;
        os::common::Logger::info("os-shell",
                                 "Launched non-root desktop (pid=" + std::to_string(desktopPid) +
                                 ", uid=" + std::to_string(user.uid) + ")");

        // Serve in-session PAM unlock verification requests until desktop exits
        const std::string pamSvc = osConf.getString("pam_service", "os-login");
        while (!g_stopRequested) {
            std::string reqUser;
            std::string reqPass;
            if (!os::shell::ipc::recvString(deskSv[0], reqUser) ||
                !os::shell::ipc::recvString(deskSv[0], reqPass)) {
                os::shell::ipc::wipeString(reqPass);
                break;
            }
            if (reqUser.rfind("\x01BIO:", 0) == 0) {
                os::shell::ipc::wipeString(reqPass);
                const std::string bioUser = reqUser.substr(5);
                if (bioUser != user.username) {
                    os::shell::ipc::sendString(deskSv[0], "ERR:Biometric user mismatch.");
                    continue;
                }
                const std::string tmplPath = user.homeDir + "/.local/share/os-biometrics/" + user.username + ".tmpl";
                struct stat bioSt{};
                if (::stat(tmplPath.c_str(), &bioSt) != 0 ||
                    bioSt.st_uid != user.uid ||
                    (bioSt.st_mode & 077) != 0) {
                    os::shell::ipc::sendString(deskSv[0], "ERR:Biometric template missing or unsafe permissions.");
                    continue;
                }
                os::auth::PamAuthenticator pamAuth(pamSvc);
                std::string acctErr;
                if (pamAuth.verifyAccount(bioUser, &acctErr)) {
                    os::shell::ipc::sendString(deskSv[0], "OK");
                } else {
                    os::shell::ipc::sendString(
                        deskSv[0], "ERR:" + (acctErr.empty() ? "Account verification failed." : acctErr));
                }
                continue;
            }
            if (reqUser != user.username) {
                os::shell::ipc::wipeString(reqPass);
                os::shell::ipc::sendString(deskSv[0], "ERR:Use Switch User to sign in as another account.");
                continue;
            }
            os::auth::PamAuthenticator pamAuth(pamSvc);
            auto authRes = pamAuth.authenticate(reqUser, reqPass);
            os::shell::ipc::wipeString(reqPass);
            if (authRes.authenticated) {
                os::shell::ipc::sendString(deskSv[0], "OK");
            } else {
                os::shell::ipc::sendString(
                    deskSv[0],
                    "ERR:" + (authRes.errorMessage.empty() ? "Incorrect password." : authRes.errorMessage));
            }
        }
        close(deskSv[0]);

        int desktopStatus = 0;
        pid_t waitedPid = -1;
        do {
            waitedPid = waitpid(desktopPid, &desktopStatus, 0);
        } while (waitedPid < 0 && errno == EINTR);
        if (waitedPid == desktopPid) {
            if (WIFEXITED(desktopStatus)) {
                os::common::Logger::info(
                    "os-shell",
                    "Non-root desktop session exited with status " +
                    std::to_string(WEXITSTATUS(desktopStatus)));
            } else if (WIFSIGNALED(desktopStatus)) {
                os::common::Logger::warn(
                    "os-shell",
                    "Non-root desktop session terminated by signal " +
                    std::to_string(WTERMSIG(desktopStatus)));
            }
        } else {
            os::common::Logger::error(
                "os-shell",
                "Failed waiting for non-root desktop process: " +
                std::string(std::strerror(errno)));
        }
        g_activeChildPid = -1;

        displayManager.restoreDisplayAccess();
        sessionManager.endSession();
        skipBoot = true;
    }

    displayManager.setVtGraphicsMode(false);
    return 0;
}

} // namespace

int main(int argc, char* argv[]) {
    bool greeterMode = false;
    bool desktopMode = false;
    bool skipBoot = false;
    int authFd = -1;
    QString desktopUser;

    for (int i = 1; i < argc; ++i) {
        if (std::strcmp(argv[i], "--greeter") == 0) {
            greeterMode = true;
        } else if (std::strcmp(argv[i], "--desktop") == 0) {
            desktopMode = true;
        } else if (std::strcmp(argv[i], "--skip-boot") == 0) {
            skipBoot = true;
        } else if (std::strcmp(argv[i], "--auth-fd") == 0 && i + 1 < argc) {
            authFd = std::atoi(argv[++i]);
        } else if (std::strcmp(argv[i], "--user") == 0 && i + 1 < argc) {
            desktopUser = QString::fromUtf8(argv[++i]);
        }
    }

    os::common::Config osConf;
    osConf.loadFromFile(resolveConfigPath("OS_CONF_PATH", OS_DEFAULT_CONF_PATH));

    os::display::DisplayConfig dispConf;
    dispConf.qtPlatform = osConf.getString("qt_platform", "eglfs");
    dispConf.eglfsIntegration = osConf.getString("eglfs_integration", "eglfs_kms");
    dispConf.drmDevice = osConf.getString("drm_device", "/dev/dri/card0");
    dispConf.ttyDevice = osConf.getString("tty_device", "/dev/tty1");
    dispConf.preferredWidth = osConf.getInt("display_width", 1366);
    dispConf.preferredHeight = osConf.getInt("display_height", 768);

    os::display::DisplayManager displayManager(dispConf);

    if (desktopMode) {
        os::common::Logger::info("os-shell",
                                 "Starting non-root desktop session (uid=" +
                                 std::to_string(getuid()) + ")");
        return runUiProcess(argc, argv, osConf, displayManager,
                            QStringLiteral("desktop"), desktopUser, authFd);
    }

    if (greeterMode || geteuid() != 0) {
        os::common::Logger::info("os-shell", "Starting greeter UI");
        return runUiProcess(argc, argv, osConf, displayManager,
                            skipBoot ? QStringLiteral("login") : QStringLiteral("boot"),
                            QString(), authFd);
    }

    os::common::Logger::info("os-shell", "Starting OS Shell supervisor v0.1");
    return runSupervisor("/proc/self/exe", osConf, displayManager);
}
