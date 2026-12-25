#include <QString>
#include <QByteArray>
#include <QObject>
#include <QUrl>
#include <QDir>
#include <string.h>
#include <stdio.h>
#include "FileBuffer.hpp"

// TODO: write an insert function

bool FileBuffer::removeChar() {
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

// inserts text at the current position
bool FileBuffer::insert(const QString& text) {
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
bool FileBuffer::write(const QString& text) {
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

const char *FileBuffer::getConstPath() {
	// keep the UTF-8 encoding alive for the returned pointer
	static thread_local QByteArray pathUtf8;
	pathUtf8 = this->selfFilePath.toUtf8();
	return pathUtf8.constData();
}

// writes the contents of this->buffer to file
bool FileBuffer::flush() {
	// cant write if read only
	if(this->readOnly || !this->currentFilePtr) return false;

	// get selfFilePath as const char*
	const char *path = getConstPath();
	if(!path || *path == 0)
		return false;
	fclose(this->currentFilePtr);
	this->currentFilePtr = nullptr;

	// remove the file, so we're writing fresh data
	remove(path);

	// re-open then write buffer data
	this->currentFilePtr = fopen(path, "w+b");
	if(!this->currentFilePtr)
		return false;
	// don't write the trailing NUL terminator
	size_t writeLen = (this->buffer && this->currentBufferSize > 0)
		? this->currentBufferSize - 1 : 0;
	if(writeLen > 0
		&& fwrite(this->buffer, 1, writeLen, this->currentFilePtr) != writeLen)
		return false;
	if(fflush(this->currentFilePtr) != 0)
		return false;
	if(!getFileSize())
		return false;

	emit positionChanged();
	emit contentsChanged();
	return true;
}

// reads the current contents of the opened file.
// WARNING: destroys any non-written data in the buffer
bool FileBuffer::read() {
	if(!this->currentFilePtr) return false;

	// read file data and free old buffer
	if(!getFileSize()) return false;

	char *data = (char*)calloc(this->currentFileSize + 1, 1);
	if(!data) return false;

	if(fseek(this->currentFilePtr, 0, SEEK_SET) != 0) {
		free(data);
		return false;
	}
	size_t readLen = fread(data, 1, this->currentFileSize, this->currentFilePtr);
	if(readLen != this->currentFileSize) {
		free(data);
		return false;
	}
	data[this->currentFileSize] = '\0';

	if(this->buffer)
		free(this->buffer);

	this->buffer = data;
	this->currentBufferSize = this->currentFileSize + 1;
	this->position = 0;

	emit contentsChanged();
	emit positionChanged();
	return true;
}

bool FileBuffer::getFileSize() {
	if(!this->currentFilePtr) return false;
	if(fseek(this->currentFilePtr, 0, SEEK_END) != 0)
		return false;
	long size = ftell(this->currentFilePtr);
	if(size < 0)
		return false;
	this->currentFileSize = static_cast<size_t>(size);
	rewind(this->currentFilePtr);
	return true;
}

// attempts to open a new file buffer at path
bool FileBuffer::open(const char *path) {
	// validate path
	if(!path || *path == '\0')
		return false;

	bool readOnly = false;
	FILE *f = fopen(path, "r+b");
	if(!f) {
		// unable to open read-write, try just read
		f = fopen(path, "rb");
		if(!f)
			return false;
		readOnly = true;
	}
	// opened successfully, swap out pointers
	if(this->currentFilePtr)
		fclose(this->currentFilePtr);
	this->currentFilePtr = f;
	this->readOnly = readOnly;

	if(this->buffer) {
		free(this->buffer);
		this->buffer = nullptr;
	}
	this->currentBufferSize = 0;
	this->position = 0;

	// get file size and reset seek pos
	getFileSize();

	emit contentsChanged();
	return true;
}

void FileBuffer::setFilePath(const QString& path) {
	QString localPath = path;
	if(path.startsWith("file:", Qt::CaseInsensitive)) {
		QUrl url(path);
		if(url.isLocalFile())
			localPath = url.toLocalFile();
	}
	localPath = QDir::toNativeSeparators(localPath);
	this->selfFilePath = localPath;

	// convert QString to const char*
	QByteArray pathUtf8 = localPath.toUtf8();
	const char *pathPtr = pathUtf8.constData();

	this->open(pathPtr);

	emit filePathChanged();
}

bool FileBuffer::seek(int offset) {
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
	if(this->currentFilePtr)
		fclose(this->currentFilePtr);
	if(this->buffer)
		free(this->buffer);
}
