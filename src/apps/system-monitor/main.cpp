#include "SystemMonitorController.hpp"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>

int main(int argc, char* argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("System Monitor"));
    app.setOrganizationName(QStringLiteral("ProjectOS"));

    os::sysmon::SystemMonitorController controller;
    controller.setActive(true);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("systemMonitorController"), &controller);
    engine.load(QUrl(QStringLiteral("qrc:/qml/apps/SystemMonitorStandalone.qml")));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    return app.exec();
}
