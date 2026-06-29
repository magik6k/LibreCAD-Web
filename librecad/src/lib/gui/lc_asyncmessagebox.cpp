#include "lc_asyncmessagebox.h"
#include <QMessageBox>
#include <QWidget>

namespace lc {

void asyncMessageBox(QWidget* parent, QMessageBox::Icon icon,
                     const QString& title, const QString& text,
                     QMessageBox::StandardButtons buttons,
                     MessageBoxCallback callback) {
    auto* msgBox = new QMessageBox(icon, title, text, buttons, parent);
    msgBox->setAttribute(Qt::WA_DeleteOnClose);
    if (callback) {
        QObject::connect(msgBox, &QDialog::finished, msgBox, [callback](int result) {
            callback(static_cast<QMessageBox::StandardButton>(result));
        });
    }
    msgBox->open();
}

void asyncWarning(QWidget* parent, const QString& title, const QString& text,
                 QMessageBox::StandardButtons buttons, MessageBoxCallback callback) {
    asyncMessageBox(parent, QMessageBox::Warning, title, text, buttons, callback);
}

void asyncCritical(QWidget* parent, const QString& title, const QString& text,
                  QMessageBox::StandardButtons buttons, MessageBoxCallback callback) {
    asyncMessageBox(parent, QMessageBox::Critical, title, text, buttons, callback);
}

void asyncInformation(QWidget* parent, const QString& title, const QString& text,
                     QMessageBox::StandardButtons buttons, MessageBoxCallback callback) {
    asyncMessageBox(parent, QMessageBox::Information, title, text, buttons, callback);
}

void asyncQuestion(QWidget* parent, const QString& title, const QString& text,
                  MessageBoxCallback callback, QMessageBox::StandardButtons buttons) {
    asyncMessageBox(parent, QMessageBox::Question, title, text, buttons, callback);
}

} // namespace lc
