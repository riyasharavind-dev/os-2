#include <QCoreApplication>
#include <QGuiApplication>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QVariantMap>

#include <cstdlib>
#include <iostream>

#define CHECK(condition)                                                                            \
    do {                                                                                            \
        if (!(condition)) {                                                                         \
            std::cerr << "CHECK failed at line " << __LINE__ << ": " #condition << "\n";          \
            return EXIT_FAILURE;                                                                    \
        }                                                                                           \
    } while (false)

int main(int argc, char** argv) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);

    QQmlEngine engine;
    engine.rootContext()->setContextProperty(
        QStringLiteral("shellController"),
        QVariantMap{{QStringLiteral("clockWeekdayText"), QStringLiteral("Monday")},
                    {QStringLiteral("clockDateText"), QStringLiteral("June 10")},
                    {QStringLiteral("clockTime24Text"), QStringLiteral("9:41")}});
    engine.rootContext()->setContextProperty(
        QStringLiteral("batteryMonitor"),
        QVariantMap{{QStringLiteral("available"), true},
                    {QStringLiteral("percentage"), 100},
                    {QStringLiteral("charging"), false},
                    {QStringLiteral("full"), true}});

    QQmlComponent component(&engine, QUrl(QStringLiteral("qrc:/qml/desktop/ControlBar.qml")));
    if (component.status() != QQmlComponent::Ready) {
        std::cerr << component.errorString().toStdString() << "\n";
        return EXIT_FAILURE;
    }

    QObject* bar = component.create();
    CHECK(bar != nullptr);
    CHECK(bar->objectName() == QStringLiteral("controlBarRoot"));
    CHECK(bar->property("width").toInt() == 320);
    CHECK(bar->property("height").toInt() == 49);

    QObject* clock = bar->findChild<QObject*>(QStringLiteral("controlBarClock"));
    QObject* batteryPercentage = bar->findChild<QObject*>(QStringLiteral("controlBarBatteryPercentage"));
    QObject* controls = bar->findChild<QObject*>(QStringLiteral("controlBarControls"));
    QObject* notifications = bar->findChild<QObject*>(QStringLiteral("controlBarNotifications"));
    CHECK(clock != nullptr);
    CHECK(clock->property("text").toString() == QStringLiteral("Mon Jun 10 9:41"));
    CHECK(batteryPercentage != nullptr);
    CHECK(batteryPercentage->property("text").toString() == QStringLiteral("100%"));
    CHECK(controls != nullptr);
    CHECK(controls->property("iconName").toString() == QStringLiteral("controls"));
    CHECK(notifications != nullptr);
    CHECK(notifications->property("iconName").toString() == QStringLiteral("bell"));
    bar->setProperty("hasUnreadNotifications", true);
    CHECK(notifications->property("hasBadge").toBool());

    delete bar;
    QCoreApplication::processEvents();
    std::cout << "control_bar_test: all assertions passed\n";
    return EXIT_SUCCESS;
}
