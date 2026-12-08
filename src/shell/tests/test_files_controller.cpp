#include "FilesController.hpp"
#include "StorageMonitor.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTextStream>

#include <cassert>
#include <iostream>

using os::shell::FilesController;
using os::shell::StorageMonitor;

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);

    QTemporaryDir tempDir;
    assert(tempDir.isValid());

    StorageMonitor storage;
    FilesController files(&storage);
    files.setHomeRootForTesting(tempDir.path());

    // 1. Create folder and navigate into it
    assert(files.createFolder(QStringLiteral("Projects")));
    const QString projPath = QDir(tempDir.path()).filePath(QStringLiteral("Projects"));
    assert(QFileInfo::exists(projPath));

    files.openPath(projPath);
    assert(files.currentPath() == projPath);
    assert(files.canGoBack());
    assert(files.canGoUp());

    // Back and Forward
    files.goBack();
    assert(files.currentPath() == tempDir.path());
    assert(files.canGoForward());
    files.goForward();
    assert(files.currentPath() == projPath);

    // 2. Create a file inside Projects
    const QString fileA = QDir(projPath).filePath(QStringLiteral("notes.txt"));
    {
        QFile f(fileA);
        assert(f.open(QIODevice::WriteOnly | QIODevice::Text));
        QTextStream out(&f);
        out << "hello os";
    }
    files.refresh();
    assert(files.entries().size() == 1);

    // 3. Rename
    assert(files.renameItem(fileA, QStringLiteral("readme.txt")));
    const QString fileB = QDir(projPath).filePath(QStringLiteral("readme.txt"));
    assert(QFileInfo::exists(fileB));
    assert(!QFileInfo::exists(fileA));

    // 4. Copy & Paste
    files.copyItems({fileB});
    assert(files.pasteItems());
    const QString fileCopy = QDir(projPath).filePath(QStringLiteral("readme (copy).txt"));
    assert(QFileInfo::exists(fileCopy));

    // 5. Search & Sort
    files.setSearchQuery(QStringLiteral("copy"));
    assert(files.entries().size() == 1);
    files.setSearchQuery(QString());
    assert(files.entries().size() == 2);

    // 6. Properties
    const QVariantMap props = files.getProperties(fileB);
    assert(props.value(QStringLiteral("name")).toString() == QStringLiteral("readme.txt"));
    assert(props.value(QStringLiteral("fileType")).toString() == QStringLiteral("document"));

    // 7. Move to another folder
    assert(files.createFolder(QStringLiteral("Archive")));
    const QString archivePath = QDir(projPath).filePath(QStringLiteral("Archive"));
    assert(files.moveItems({fileCopy}, archivePath));
    assert(QFileInfo::exists(QDir(archivePath).filePath(QStringLiteral("readme (copy).txt"))));

    // 8. Delete -> Trash -> Restore
    assert(files.deleteItems({fileB}));
    assert(!QFileInfo::exists(fileB));
    files.selectSection(QStringLiteral("trash"));
    assert(files.isTrash());
    assert(files.entries().size() == 1);
    const QString trashedPath = files.entries().first().toMap().value(QStringLiteral("path")).toString();
    assert(files.restoreFromTrash({trashedPath}));
    assert(QFileInfo::exists(fileB));

    std::cout << "test_files_controller: all assertions passed\n";
    return 0;
}
