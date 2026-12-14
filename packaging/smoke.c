#include "signal_ffi.h"

int main(void) {
    signal_ffi_version_0_106_1();
    SignalMutPointerPrivateKey key = {0};
    if (signal_privatekey_generate(&key) != NULL || key.raw == NULL)
        return 1;
    return signal_privatekey_destroy(key) != NULL;
}
