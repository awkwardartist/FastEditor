#pragma once
#include <QObject>
#include <QString>

class QFile;

#ifndef __cplusplus

#else

class FileBuffer : public QObject {
	Q_OBJECT
	Q_PROPERTY(QString filePath READ filePath WRITE setFilePath NOTIFY filePathChanged)
	Q_PROPERTY(QString contents READ contents NOTIFY contentsChanged)
	Q_PROPERTY(qint64 pos READ getPosition WRITE setPosition NOTIFY positionChanged)
	Q_PROPERTY(bool modified READ isModified NOTIFY modifiedChanged)
private:
	QString selfFilePath = "";
	QFile *currentFilePtr = nullptr;

	qint64 position = 0;
	size_t currentFileSize = 0;
	bool readOnly = false;

	char *buffer = nullptr;
	size_t currentBufferSize = 0;

	bool modified = false; // set to true if buffer was modified without flush

	bool open(const QString& path);

	public:
	explicit FileBuffer(QObject *parent = nullptr) : QObject(parent) { }
	~FileBuffer();

	// file path property
	QString filePath() const { return selfFilePath; }
	void setFilePath(const QString& path);

	QString contents() {
		return (buffer != 0) ? QString(buffer) : QString("");
	}

	// QML exposes this as a JS number
	qint64 getPosition() const { return this->position; }
	void setPosition(qint64 p) {
		if(p == this->position) return;
		if(p >= this->currentBufferSize)
			return;
		if(p < 0) return;

		this->position = p;
		emit positionChanged();
	}

	// buffer manipulation functions (exposed to QML)
	Q_INVOKABLE bool seek(int offset);							// moves the current position by "offset" if in bounds
	Q_INVOKABLE bool read();									// reads current file contents into buffer
	Q_INVOKABLE bool flush();									// writes current buffer contents into currently open file
	Q_INVOKABLE bool write(const QString& text);				// writes "text" to the buffer at current position
	Q_INVOKABLE bool write(qint64 at, const QString& text);		// seeks to "at" then writes "text" to buffer
	Q_INVOKABLE bool insert(const QString& text);				// inserts "text" into the buffer at current position
	Q_INVOKABLE bool insert(qint64 at, const QString& text);	// inserts "text" into the buffer at "at" position
	Q_INVOKABLE bool removeChar();
	Q_INVOKABLE bool removeRange(qint64 start, qint64 length);
	Q_INVOKABLE void copyToClipboard(const QString& text);
	Q_INVOKABLE QString clipboardText() const;
	Q_INVOKABLE qint64 getX();
	Q_INVOKABLE qint64 getY();
	Q_INVOKABLE bool move(qint64 x, qint64 y);
	Q_INVOKABLE bool fileOpen() const { return (this->currentFilePtr != 0); }
	Q_INVOKABLE qint64 countLines();
	Q_INVOKABLE qint64 getLastPosition();						// gets the position of the last char in buffer
	Q_INVOKABLE bool isModified() { return modified; }

signals:
	void modifiedChanged();
	void positionChanged();
	void contentsChanged();
	void filePathChanged();
};

#endif
