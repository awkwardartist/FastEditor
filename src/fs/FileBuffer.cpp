#include <QString>
#include <QByteArray>
#include <QObject>
#include <QUrl>
#include <QFile>
#include <QSaveFile>
#include <QGuiApplication>
#include <QClipboard>
#include <stdlib.h>
#include <string.h>
#include "string/String.h"
#include "fs/FileBuffer.hpp"

// TODO: Add X, Y positions and
// write FileBuffer::move(int x, int y)

// returns the total number of lines in
// the current buffer
qint64 FileBuffer::countLines() {
	qint64 y = 0;
	if(!this->buffer || !this->currentBufferSize) return y;

	// count number of new lines
	++y;
	for(size_t i = 0; i < this->currentBufferSize; ++i)
		if(this->buffer[i] == '\n') ++y;
	// return line count
	return y;
}
// moves the cursor to absolute column x on line y (0-based)
Q_INVOKABLE bool FileBuffer::move(qint64 x, qint64 y) {
	if(!this->buffer || x < 0 || y < 0) return false;

	const qint64 contentSize = this->currentBufferSize > 0
		? static_cast<qint64>(this->currentBufferSize - 1) : 0;

	// find the start of line y
	qint64 lineStart = 0;
	qint64 line = 0;
	for(qint64 i = 0; i < contentSize; ++i) {
		if(line == y) break;
		if(this->buffer[i] == '\n') {
			++line;
			lineStart = i + 1;
		}
	}
	if(line != y) return false;

	// find the end of that line (newline or end of content)
	qint64 lineEnd = lineStart;
	while(lineEnd < contentSize && this->buffer[lineEnd] != '\n')
		++lineEnd;

	// clamp the column to the line length, like a normal editor
	const qint64 lineLength = lineEnd - lineStart;
	const qint64 targetX = (x < lineLength) ? x : lineLength;

	this->position = lineStart + targetX;
	emit positionChanged();
	return true;
}

qint64 FileBuffer::getY() {
	if(!this->buffer) return 0;
	qint64 y = 0;
	for(qint64 i = 0; i < this->position; ++i)
		if(this->buffer[i] == '\n') ++y;
	return y;
}

// gets the current X position
qint64 FileBuffer::getX() {
	if(!this->buffer || this->position <= 0) return 0;

	qint64 start = 0;
	for(qint64 i = this->position - 1; i >= 0; --i) {
		if(this->buffer[i] == '\n') {
			start = i + 1;
			break;
		}
	}
	return this->position - start;
}

/*
Q_INVOKABLE bool FileBuffer::removeChar() {
	if(!this->position || !this->buffer || !this->currentBufferSize)
		return false;

	char *newBuffer = (char*)calloc(1, this->currentBufferSize - 1);
	for(int i = 0, j = 0; i < this->currentBufferSize; ++i) {
		if(i == this->position - 1) continue;
		newBuffer[j++] = this->buffer[i];
	}
	free(this->buffer);
	this->buffer = newBuffer;
	this->currentBufferSize--;
	this->position--;

	// contents first: updating text resets TextEdit.cursorPosition,
	// so positionChanged must fire afterwards to restore it
	emit contentsChanged();
	emit positionChanged();
	return true;
}
*/
Q_INVOKABLE bool FileBuffer::removeChar() {
	if(!this->position || !this->buffer || this->position > this->currentBufferSize)
		return false;
	// attempt to pop char
	char chr = '\0';
	char *newBuffer = strPop(this->buffer, &chr, this->position - 1);
	if(!newBuffer)
		return false;

	// successful
	free(this->buffer);
	this->buffer = newBuffer;
	this->currentBufferSize--;
	this->position--;

	// contents first: updating text resets TextEdit.cursorPosition,
	// so positionChanged must fire afterwards to restore it
	emit contentsChanged();
	emit positionChanged();
	return true;
}

// removes length bytes starting at start, in one move
Q_INVOKABLE bool FileBuffer::removeRange(qint64 start, qint64 length) {
	if(!this->buffer || this->currentBufferSize == 0 || length <= 0)
		return false;

	const qint64 contentSize = static_cast<qint64>(this->currentBufferSize - 1);
	if(start < 0 || start >= contentSize)
		return false;
	if(length > contentSize - start)
		length = contentSize - start;

	const qint64 tailStart = start + length;
	const qint64 tailLength = contentSize - tailStart;
	if(tailLength > 0)
		memmove(&this->buffer[start], &this->buffer[tailStart], static_cast<size_t>(tailLength));

	const qint64 newContentSize = contentSize - length;
	this->buffer[newContentSize] = '\0';
	this->currentBufferSize = static_cast<size_t>(newContentSize + 1);
	this->currentFileSize = static_cast<size_t>(newContentSize);

	if(this->position >= tailStart)
		this->position -= length;
	else if(this->position > start)
		this->position = start;

	emit contentsChanged();
	emit positionChanged();
	return true;
}

Q_INVOKABLE qint64 FileBuffer::getLastPosition() {
	// if buffer is of size 0, return -1, otherwise
	// return buffer size - 1
	return (!this->currentBufferSize) ? 0 : this->currentBufferSize - 1;
}

Q_INVOKABLE void FileBuffer::copyToClipboard(const QString& text) {
	QGuiApplication::clipboard()->setText(text);
}

QString FileBuffer::clipboardText() const {
	return QGuiApplication::clipboard()->text();
}

Q_INVOKABLE bool FileBuffer::insert(qint64 at, const QString& text) {
	if(at >= this->currentBufferSize) return false;
	else if(at < 0) return false;

	// set position and insert into buffer
	this->position = at;
	return this->insert(text);
}

// inserts text at the current position
/*
Q_INVOKABLE bool FileBuffer::insert(const QString& text) {
	if(!this->buffer) return this->write(text);

	QByteArray textUtf8 = text.toUtf8();
	if(textUtf8.isEmpty()) return false;

	const size_t len = static_cast<size_t>(textUtf8.size());
	const char *rawText = textUtf8.constData();
	const size_t newSize = len + this->currentBufferSize;
	char *newBuffer = (char*)calloc(newSize, 1);

	// copy up until current position
	for(int i = 0; i < this->position; ++i)
		newBuffer[i] = this->buffer[i];
	// now copy in text
	for(int i = 0, j = this->position; i < len; ++i) {
		newBuffer[j++] = rawText[i];
	}
	// get the rest. Not proud of this line.
	for(int i = this->position + len, j = this->position;
			j < this->currentBufferSize && i < newSize; ++j) {
		newBuffer[i++] = this->buffer[j];
	}
	free(this->buffer);
	this->buffer = newBuffer;
	this->currentBufferSize += len;
	this->position += len;

	emit contentsChanged();
	emit positionChanged();
	return true;
}
*/
Q_INVOKABLE bool FileBuffer::insert(const QString& text) {
	// if buffer unallocated, do a raw write (which allocates)
	if(!this->buffer) return this->write(text);

	// convert text to const char*
	QByteArray textUtf8 = text.toUtf8();
	if(textUtf8.isEmpty()) return false;

	const size_t len = static_cast<size_t>(textUtf8.size());
	const size_t newSize = len + this->currentBufferSize;
	const char *rawText = (const char*)textUtf8.constData();
	if(!len || !newSize || !len || !newSize || !rawText) return false;

	// now insert to buffer
	char *newBuffer = strInsert(this->buffer, rawText, len, this->position);
	if(!newBuffer) return newBuffer;

	// replace this->buffer with newBuffer and return
	this->position += len;
	this->currentBufferSize += len;
	if(this->buffer)
		free(this->buffer);
	this->buffer = (char*)newBuffer;
	emit contentsChanged();
	emit positionChanged();
	return true;
}
Q_INVOKABLE bool FileBuffer::write(qint64 at, const QString& text) {
	if(at >= this->currentBufferSize) return false;
	else if(at < 0) return false;

	// set position and write text to buffer
	this->position = at;
	return this->write(text);
}

/*
Q_INVOKABLE bool FileBuffer::write(const QString& text) {
	QByteArray textUtf8 = text.toUtf8();
	if(textUtf8.isEmpty()) return false;

	const size_t len = static_cast<size_t>(textUtf8.size());
	if(!this->buffer) {
		// open buffer if not open already
		if(!(this->buffer = (char*)calloc(len + 1, 1)))
			return false;
		this->currentBufferSize = len + 1;
		this->position = 0;
	} else if(len + this->position + 1 > this->currentBufferSize) {
		// only grow when the write doesn't fit in the existing buffer
		size_t newSize = len + this->position + 1;
		char *newBuffer = (char*)realloc(this->buffer, newSize);
		if(!newBuffer) return false;
		this->buffer = newBuffer;
		this->currentBufferSize = newSize;
	}
	// overwrite in place, preserving the rest of the buffer
	memcpy(&this->buffer[this->position], textUtf8.constData(), len);
	this->position += len;
	this->buffer[this->currentBufferSize - 1] = '\0';

	emit contentsChanged();
	emit positionChanged();
	return true;
}
*/
Q_INVOKABLE bool FileBuffer::write(const QString& text) {
	QByteArray textUtf8 = text.toUtf8();
	if(textUtf8.isEmpty()) return false;

	const size_t len = static_cast<size_t>(textUtf8.size());
	const char *rawText = (const char*)text.constData();
	if(!rawText) return false;

	// attempt to write to buffer
	char *newBuffer = strWrite(this->buffer, rawText, len, this->position);
	if(!newBuffer)
		return false;
	// successfully wrote
	if(this->buffer)
		free(this->buffer);
	this->position += len;
	this->currentBufferSize += len;
	this->buffer = newBuffer;
	emit contentsChanged();
	emit positionChanged();
	return true;
}

// writes the contents of this->buffer to file atomically
Q_INVOKABLE bool FileBuffer::flush() {
	// cant write if read only, or nothing has been loaded into the buffer
	if(this->readOnly) return false;
	if(!this->buffer || this->currentBufferSize == 0) return false;
	if(this->selfFilePath.isEmpty()) return false;

	if(this->currentFilePtr) {
		this->currentFilePtr->close();
		delete this->currentFilePtr;
		this->currentFilePtr = nullptr;
	}

	// write to a temp file and atomically replace the original
	QSaveFile file(this->selfFilePath);
	if(!file.open(QIODevice::WriteOnly))
		return false;
	// don't write the trailing NUL terminator
	const qint64 writeLen = static_cast<qint64>(this->currentBufferSize - 1);
	if(writeLen > 0 && file.write(this->buffer, writeLen) != writeLen) {
		file.cancelWriting();
		return false;
	}
	const bool committed = file.commit();

	// reopen so the buffer is still usable after flushing
	if(!open(this->selfFilePath))
		return false;
	if(!committed)
		return false;

	emit positionChanged();
	emit contentsChanged();
	return true;
}

// reads the current contents of the opened file.
// WARNING: destroys any non-written data in the buffer
Q_INVOKABLE bool FileBuffer::read() {
	if(!this->currentFilePtr || !this->currentFilePtr->isOpen()) return false;
	if(!this->currentFilePtr->seek(0)) return false;

	const QByteArray bytes = this->currentFilePtr->readAll();
	if(this->currentFilePtr->error() != QFileDevice::NoError)
		return false;

	const size_t size = static_cast<size_t>(bytes.size());
	char *data = (char*)calloc(size + 1, 1);
	if(!data) return false;
	memcpy(data, bytes.constData(), size);
	data[size] = '\0';

	if(this->buffer)
		free(this->buffer);

	this->buffer = data;
	this->currentFileSize = size;
	this->currentBufferSize = size + 1;
	this->position = 0;

	emit contentsChanged();
	emit positionChanged();
	return true;
}

// attempts to open a new file buffer at path
bool FileBuffer::open(const QString& path) {
	// validate path
	if(path.isEmpty())
		return false;

	QFile *f = new QFile(path);
	bool readOnly = false;
	if(!f->open(QIODevice::ReadWrite)) {
		// unable to open read-write, try just read
		if(!f->open(QIODevice::ReadOnly)) {
			delete f;
			return false;
		}
		readOnly = true;
	}
	// opened successfully, swap out pointers
	if(this->currentFilePtr) {
		this->currentFilePtr->close();
		delete this->currentFilePtr;
	}
	this->currentFilePtr = f;
	this->readOnly = readOnly;
	this->currentFileSize = static_cast<size_t>(f->size());

	// keep the in-memory buffer intact: read() replaces it explicitly,
	// and save-as flows set filePath then flush without reloading.
	return true;
}

void FileBuffer::setFilePath(const QString& path) {
	QString localPath = path;
	if(path.startsWith("file:", Qt::CaseInsensitive)) {
		QUrl url(path);
		if(url.isLocalFile())
			localPath = url.toLocalFile();
	}
	this->selfFilePath = localPath;

	this->open(localPath);

	emit filePathChanged();
}

Q_INVOKABLE bool FileBuffer::seek(int offset) {
	const qint64 newPos = this->position + offset;
	const qint64 endPos = (this->buffer && this->currentBufferSize > 0)
		? static_cast<qint64>(this->currentBufferSize - 1)
		: static_cast<qint64>(this->currentFileSize);

	if(newPos < 0 || newPos > endPos) return false;

	this->position = newPos;
	emit positionChanged();
	return true;
}

FileBuffer::~FileBuffer() {
	if(this->currentFilePtr) {
		this->currentFilePtr->close();
		delete this->currentFilePtr;
	}
	if(this->buffer)
		free(this->buffer);
}
