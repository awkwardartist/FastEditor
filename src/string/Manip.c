#include "string/String.h"
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

char *strWrite(char *s, const char *toWrite, size_t count, size_t at) {
	size_t s_size = 0;
	char *out = s;
	if(!s) {
		// allocate s if not already
		if(!(s = calloc(count + 1, 1)))
			return NULL;
		s_size = count + 1;
		out = s;
	} else if(count + at + 1 > strlen(s)) {
		// only grow if toWrite doesn't fit
		size_t newSize = count + at + 1;
		s = realloc(s, newSize);
		if(!s) 
			return NULL;
	}
	// write to s
	if(memcpy(&s[at], toWrite, count)) return out;
	else return NULL;
}

// inserts "count" chars into "s" from "toInsert" starting
// at offset "at" in "s"
char *strInsert(char *s, const char *toInsert, size_t count, size_t at) {
	if(!s || !toInsert) return 0;

	// get length of strings
	size_t s_len = strlen(s);
	size_t ins_len = strlen(toInsert);
	size_t total = s_len + ins_len + 1;
	if(!s_len || !ins_len) return 0;

	// allocate new buffer and insert
	char *newStr = calloc(total, 1);
	if(!newStr) return NULL;

	// copy up until current position
	for(size_t i = 0; i < at; ++i)
		newStr[i] = s[i];
	// now copy in toInsert starting at "at"
	for(size_t i = 0, j = at; i < ins_len; ++i, ++j)
		newStr[j] = toInsert[i];
	// get the rest starting after toInsert
	for(size_t i = at + ins_len, j = at; j < s_len && i < total; ++j, ++i)
		newStr[i] = s[j];

	// successfully inserted
	return newStr;
}
