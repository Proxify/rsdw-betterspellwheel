/* Shared with Together c2da7eb6. Authenticode appends its certificate table
 * after the payload. Ignore the table only if the PE header describes a
 * complete table at EOF. The installer must still validate its own trailer. */
#ifndef RSENCE_SIG_H
#define RSENCE_SIG_H
#include <string.h>

static unsigned long rs_sig_u32(const unsigned char *p) { return p[0] | p[1] << 8 | p[2] << 16 | (unsigned long)p[3] << 24; }

static unsigned long long rs_payload_len(const unsigned char *buf, unsigned long long len)
{
    if (!buf || len < 0x40 || buf[0] != 'M' || buf[1] != 'Z') return len;
    unsigned long long pe = rs_sig_u32(buf + 0x3c);
    if (pe > len || len - pe < 24 || memcmp(buf + pe, "PE\0\0", 4)) return len;
    unsigned long long opt = pe + 24, optSize = buf[pe + 20] | buf[pe + 21] << 8;
    if (len - opt < optSize || optSize < 2) return len;
    unsigned magic = buf[opt] | buf[opt + 1] << 8;
    unsigned long long dirs = magic == 0x20b ? 112 : magic == 0x10b ? 96 : 0;   /* PE32+ / PE32 data directories */
    if (!dirs || optSize < dirs) return len;
    unsigned long long count = rs_sig_u32(buf + opt + dirs - 4);   /* NumberOfRvaAndSizes */
    if (count < 5 || optSize < dirs + 5 * 8) return len;
    unsigned long long at = rs_sig_u32(buf + opt + dirs + 4 * 8), size = rs_sig_u32(buf + opt + dirs + 4 * 8 + 4);
    /* the security directory holds a FILE offset; only a table that runs to the end of the file is cut off */
    if (!at || !size || at > len || size != len - at) return len;
    return at;
}

#endif
