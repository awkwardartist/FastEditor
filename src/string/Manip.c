#include "string/String.h"
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

// removes the char s[at], writes it to *out,
// then returns the new string
char *strPop(char *s, char *out, size_t at) {
	if (!s) return NULL;

	size_t len = strlen(s);
	if (len == 0 || at >= len) return NULL;

	char *newBuffer = calloc(len, 1); // len-1 chars plus '\0'
	if (!newBuffer) return NULL;
	if (out) *out = s[at];

	for (size_t i = 0, j = 0; i < len; ++i) {
		if (i != at) newBuffer[j++] = s[i];
	}
	return newBuffer;
}

// returns a new string with "count" chars from "toWrite" written over "s"
// starting at offset "at"; "s" is left untouched (caller frees it)
char *strWrite(char *s, const char *toWrite, size_t count, size_t at) {
	if(!toWrite) return NULL;

	size_t s_len = s ? strlen(s) : 0;
	if(at > s_len) at = s_len;
	const size_t end = at + count;
	const size_t newLen = (end > s_len) ? end : s_len;

	char *out = malloc(newLen + 1);
	if(!out) return NULL;
	if(s && s_len) memcpy(out, s, s_len);
	memcpy(out + at, toWrite, count);
	out[newLen] = '\0';
	return out;
}

// inserts "count" chars into "s" from "toInsert" starting
// at offset "at" in "s"; works even when "s" is empty
char *strInsert(char *s, const char *toInsert, size_t count, size_t at) {
	if(!s || !toInsert) return NULL;

	size_t s_len = strlen(s);
	if(at > s_len) at = s_len;

	char *newStr = malloc(s_len + count + 1);
	if(!newStr) return NULL;

	if(at) memcpy(newStr, s, at);
	if(count) memcpy(newStr + at, toInsert, count);
	if(s_len > at) memcpy(newStr + at + count, s + at, s_len - at);
	newStr[s_len + count] = '\0';

	return newStr;
}
