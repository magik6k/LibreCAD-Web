#ifndef LC_ASYNCMESSAGEBOX_H
#define LC_ASYNCMESSAGEBOX_H

#include <QString>
#include <QMessageBox>
#include <functional>

class QWidget;

namespace lc {
    using MessageBoxCallback = std::function<void(QMessageBox::StandardButton)>;

    // Async replacement for QMessageBox::warning/critical/information/question.
    // Uses open() + finished signal instead of exec(). Non-blocking on all platforms.
    void asyncMessageBox(
        QWidget* parent,
        QMessageBox::Icon icon,
        const QString& title,
        const QString& text,
        QMessageBox::StandardButtons buttons = QMessageBox::Ok,
        MessageBoxCallback callback = nullptr
    );

    // Convenience wrappers matching QMessageBox static API signatures
    void asyncWarning(QWidget* parent, const QString& title, const QString& text,
                      QMessageBox::StandardButtons buttons = QMessageBox::Ok,
                      MessageBoxCallback callback = nullptr);

    void asyncCritical(QWidget* parent, const QString& title, const QString& text,
                       QMessageBox::StandardButtons buttons = QMessageBox::Ok,
                       MessageBoxCallback callback = nullptr);

    void asyncInformation(QWidget* parent, const QString& title, const QString& text,
                          QMessageBox::StandardButtons buttons = QMessageBox::Ok,
                          MessageBoxCallback callback = nullptr);

    void asyncQuestion(QWidget* parent, const QString& title, const QString& text,
                       MessageBoxCallback callback,
                       QMessageBox::StandardButtons buttons = QMessageBox::Yes | QMessageBox::No);
}

#endif // LC_ASYNCMESSAGEBOX_H
