#pragma once
#include <stddef.h>

#ifndef __cplusplus

/* is included from C, not C++ */


// inserts n chars from "toInsert" to "s"
// starting at offset "at" in "s"
extern char *strInsert(char *s, const char *ToInsert, size_t count, size_t at);
extern char *strWrite(char *s, const char *toWrite, size_t count, size_t at);
#else

// inserts n chars from "toInsert" to "s"
// starting at offset "at" in "s"
extern "C" char *strInsert(char *s, const char *ToInsert, size_t count, size_t at);
extern "C" char *strWrite(char *s, const char *toWrite, size_t count, size_t at);

#endif
