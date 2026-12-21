// Runs the pinned interpreter on the Mac, as a program of the iOS simulator:
//
//     engine_bytecode <standard library> <binary modules> <arguments for python>
//
// python.org's XCframework holds the interpreter as a library and no program.
// Built and run by scripts/engine_bytecode.sh.

#include <Python/Python.h>

static void check(PyStatus status) {
    if (PyStatus_Exception(status)) {
        Py_ExitStatusException(status);
    }
}

int main(int argc, char **argv) {
    if (argc < 3) {
        return 2;
    }
    PyConfig config;
    PyConfig_InitIsolatedConfig(&config);
    config.parse_argv = 1;
    config.write_bytecode = 0;
    config.use_system_logger = 0;
    // Sets are ordered by hash, so the seed is one of the inputs.
    config.use_hash_seed = 1;
    config.hash_seed = 0;
    config.module_search_paths_set = 1;
    for (int index = 1; index < 3; index++) {
        wchar_t *path = Py_DecodeLocale(argv[index], NULL);
        check(PyWideStringList_Append(&config.module_search_paths, path));
        PyMem_RawFree(path);
    }
    argv[2] = argv[0];
    check(PyConfig_SetBytesArgv(&config, argc - 2, argv + 2));
    check(Py_InitializeFromConfig(&config));
    PyConfig_Clear(&config);
    return Py_RunMain();
}
