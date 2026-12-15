cmake_minimum_required(VERSION 3.18)
project(reader_mecab LANGUAGES CXX)
include(FetchContent)
FetchContent_Declare(mecab
    URL https://codeload.github.com/taku910/mecab/tar.gz/61b90ba6e669dc2d7d533d4a80d206f3b31d52b1
    URL_HASH SHA256=7ad44f987ae0b7fd345c72a4b67e14dbe0f4bd1669d247a8aaeb0f15218a3fd1
)
FetchContent_MakeAvailable(mecab)
set(src "${mecab_SOURCE_DIR}/mecab/src")
set(units char_property connector context_id dictionary dictionary_compiler
    dictionary_generator dictionary_rewriter eval feature_index iconv_utils lbfgs
    learner learner_tagger libmecab nbest_generator param string_buffer tagger
    tokenizer utils viterbi writer)
list(TRANSFORM units PREPEND "${src}/")
list(TRANSFORM units APPEND ".cpp")
add_library(reader_mecab SHARED ${units})
set_target_properties(reader_mecab PROPERTIES CXX_STANDARD 14)
target_compile_definitions(reader_mecab PRIVATE
    DIC_VERSION=102 VERSION="0.996" PACKAGE="mecab" MECAB_DEFAULT_RC="/dev/null"
    HAVE_SYS_TYPES_H HAVE_SYS_STAT_H HAVE_FCNTL_H HAVE_STRING_H HAVE_SYS_MMAN_H
    HAVE_UNISTD_H HAVE_DIRENT_H HAVE_STDINT_H HAVE_MMAP HAVE_PTHREAD_H
    HAVE_GCC_ATOMIC_OPS MECAB_USE_UTF8_ONLY SIZEOF_LONG=${CMAKE_SIZEOF_VOID_P}
    SIZEOF_SIZE_T=${CMAKE_SIZEOF_VOID_P} SIZEOF_INT=4 SIZEOF_SHORT=2 SIZEOF_LONG_LONG=8)
target_link_options(reader_mecab PRIVATE "-Wl,-z,max-page-size=16384" "-Wl,--no-undefined")
