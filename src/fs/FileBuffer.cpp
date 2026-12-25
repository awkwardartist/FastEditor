#include <QString>
#include <QByteArray>
#include <QObject>
#include <string.h>
#include <stdio.h>
#include "src/fs/FileBuffer.hpp"
#include "FileBuffer.hpp"

bool FileBuffer::write(const QString& text) {
	QByteArray textUtf8 = text.toUtf8();
	const char *textRaw = textUtf8.constData();
	if(!textRaw) return false;

	size_t len = strlen(textRaw);
	if(!len) return false;
	if(!this->buffer) {
		// open buffer if not open already
		if(!(this->buffer = (char*)calloc(len+1, 1)))
			return false;
		this->currentBufferSize = len+1;
		this->position = 0;
	}
	// if write out of bounds, (char*)reallocate
	if(len + this->position >= this->currentBufferSize) {
		this->buffer = (char*)realloc(this->buffer, len + this->position + 1);
		this->currentBufferSize = len + this->position + 1;
		this->buffer[this->currentBufferSize - 1] = '\0';
	}
	memcpy(&this->buffer[this->position], textRaw, len);
	this->position += len;
	return true;
}

const char *FileBuffer::getConstPath() {
	QByteArray pathUtf8 = this->selfFilePath.toUtf8();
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

	// remove the file, so we're writing fresh data
	remove(path);

	// re-open then write buffer data
	this->currentFilePtr = fopen(path, "rwa");
	if(!this->currentFilePtr)
		return false;
	fwrite(this->buffer, 1, this->currentBufferSize, this->currentFilePtr);
	if(!getFileSize())
		return false;

	return true;
}

// reads the current contents of the opened file.
// WARNING: destroys any non-written data in the buffer
bool FileBuffer::read() {
	if(!this->currentFilePtr) return false;

	char *data = (char*)calloc(this->currentFileSize, 1);
	if(!data) return false;

	// read file data and free old buffer
	if(!getFileSize()) return false;
	fread(data, 1, this->currentFileSize, this->currentFilePtr);
	if(this->buffer)
		free(this->buffer);

	this->buffer = data;
	return true;
}

bool FileBuffer::getFileSize() {
	if(!this->currentFilePtr) return false;
	fseek(this->currentFilePtr, SEEK_END, 0);
	this->currentFileSize = ftell(this->currentFilePtr);
	fseek(this->currentFilePtr, SEEK_SET, 0);

	return true;
}

// attempts to open a new file buffer at path
bool FileBuffer::open(const char *path) {
	// validate path
	if(!path || strlen(path) <= 0)
		return false;

	FILE *f = fopen(path, "rw");
	if(!f) {
		// unable to open read-write, try just read
		f = fopen(path, "r");
		if(!f)
			return false;
		else this->readOnly = true;
	}
	// opened successfully, swap out pointers
	if(this->currentFilePtr)
		fclose(this->currentFilePtr);
	this->currentFilePtr = f;

	// get file size and reset seek pos
	fseek(this->currentFilePtr, SEEK_END, 0);
	this->currentFileSize = ftell(this->currentFilePtr);
	this->position = 0;
	fseek(this->currentFilePtr, SEEK_SET, 0);

	return true;
}

void FileBuffer::setFilePath(const QString& path) {
	this->selfFilePath = path;

	// convert QString to const char*
	QByteArray pathUtf8 = path.toUtf8();
	const char *pathPtr = pathUtf8.constData();

	this->open(pathPtr);
}

bool FileBuffer::seek(int offset) {
	if(offset == 0 || !this->currentFilePtr) return false;

	// check bounds
	if(this->position + offset > this->currentFileSize)
		return false;
	else if(this->position - offset < 0)
		return false;
	this->position += offset;
	return true;
}

FileBuffer::~FileBuffer() {
	if(this->currentFilePtr)
		fclose(this->currentFilePtr);
}
