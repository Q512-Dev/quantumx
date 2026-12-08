/* QuantumX: rx/q512-only enforcement.
 *
 * XMRig follows the algorithm a pool puts in a job or login result ("algo" field),
 * so a pool could switch a miner to another algorithm (for example rx/0) and
 * redirect its hash. QuantumX only mines Q512 (rx/q512): jobs for any other
 * algorithm are refused, and configured "algo"/"coin" values are forced to rx/q512.
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

#ifndef QUANTUMX_Q512_ONLY_H
#define QUANTUMX_Q512_ONLY_H


#include "base/crypto/Algorithm.h"
#include "base/io/log/Log.h"


namespace xmrig {


inline bool quantumxIsQ512(const Algorithm &algorithm)
{
    return algorithm.id() == Algorithm::RX_Q512;
}


inline const char *quantumxAlgoText(const Algorithm &algorithm, const char *raw)
{
    if (raw != nullptr && raw[0] != '\0') {
        return raw;
    }

    return algorithm.isValid() ? algorithm.name() : "unknown";
}


// Pool-originated job or login result.
inline void quantumxLogPoolAlgoRefused(const char *tag, const char *algo)
{
    LOG_ERR("%s " RED("QuantumX: pool sent non-Q512 algo ") RED_BOLD("%s") RED(", refusing"), tag ? tag : "", algo ? algo : "unknown");
}


// User configuration (config file or command line).
inline void quantumxLogConfigAlgoForced(const char *option, const char *value)
{
    LOG_WARN(YELLOW("QuantumX: %s ") YELLOW_BOLD("\"%s\"") YELLOW(" ignored; QuantumX only mines rx/q512"), option, value ? value : "");
}


} // namespace xmrig


#endif /* QUANTUMX_Q512_ONLY_H */
