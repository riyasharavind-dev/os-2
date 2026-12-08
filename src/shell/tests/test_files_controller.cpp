#include "FilesController.hpp"
#include "StorageMonitor.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTextStream>

#include <cstdlib>
#include <iostream>

#define CHECK(cond)                                                                                \
    do {                                                                                           \
        if (!(cond)) {                                                                             \
            std::cerr << "CHECK failed at " << __FILE__ << ":" << __LINE__ << ": " #cond "\n";    \
            std::exit(1);                                                                          \
        }                                                                                          \
    } while (false)

using os::shell::FilesController;
using os::shell::StorageMonitor;

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    CHECK(tempDir.isValid());

    StorageMonitor storage;
    FilesController files(&storage);
    files.setHomeRootForTesting(tempDir.path());

    // 1. Create folder and navigate into it
    CHECK(files.createFolder(QStringLiteral("Projects")));
    const QString projPath = QDir(tempDir.path()).filePath(QStringLiteral("Projects"));
    CHECK(QFileInfo::exists(projPath));

    files.openPath(projPath);
    CHECK(files.currentPath() == projPath);
    CHECK(files.canGoBack());
    CHECK(files.canGoUp());

    // Back and Forward
    files.goBack();
    CHECK(files.currentPath() == tempDir.path());
    CHECK(files.canGoForward());
    files.goForward();
    CHECK(files.currentPath() == projPath);

    // 2. Create a file inside Projects
    const QString fileA = QDir(projPath).filePath(QStringLiteral("notes.txt"));
    {
        QFile f(fileA);
        CHECK(f.open(QIODevice::WriteOnly | QIODevice::Text));
        QTextStream out(&f);
        out << "hello os";
    }
    files.refresh();
    CHECK(files.entries().size() == 1);

    // 3. Rename
    CHECK(files.renameItem(fileA, QStringLiteral("readme.txt")));
    const QString fileB = QDir(projPath).filePath(QStringLiteral("readme.txt"));
    CHECK(QFileInfo::exists(fileB));
    CHECK(!QFileInfo::exists(fileA));

    // 4. Copy & Paste
    files.copyItems({fileB});
    CHECK(files.pasteItems());
    const QString fileCopy = QDir(projPath).filePath(QStringLiteral("readme (copy).txt"));
    CHECK(QFileInfo::exists(fileCopy));

    // 5. Search & Sort
    files.setSearchQuery(QStringLiteral("copy"));
    CHECK(files.entries().size() == 1);
    files.setSearchQuery(QString());
    CHECK(files.entries().size() == 2);

    // 6. Properties
    const QVariantMap props = files.getProperties(fileB);
    CHECK(props.value(QStringLiteral("name")).toString() == QStringLiteral("readme.txt"));
    CHECK(props.value(QStringLiteral("fileType")).toString() == QStringLiteral("document"));

    // 7. Move to another folder
    CHECK(files.createFolder(QStringLiteral("Archive")));
    const QString archivePath = QDir(projPath).filePath(QStringLiteral("Archive"));
    CHECK(files.moveItems({fileCopy}, archivePath));
    CHECK(QFileInfo::exists(QDir(archivePath).filePath(QStringLiteral("readme (copy).txt"))));

    // 8. Delete -> Trash -> Restore
    CHECK(files.deleteItems({fileB}));
    CHECK(!QFileInfo::exists(fileB));
    files.selectSection(QStringLiteral("trash"));
    CHECK(files.isTrash());
    CHECK(files.entries().size() == 1);
    const QString trashedPath = files.entries().first().toMap().value(QStringLiteral("path")).toString();
    CHECK(files.restoreFromTrash({trashedPath}));
    CHECK(QFileInfo::exists(fileB));

    std::cout << "test_files_controller: all assertions passed\n";
    return 0;
}
