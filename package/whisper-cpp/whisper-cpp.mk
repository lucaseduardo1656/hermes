################################################################################
#
# whisper-cpp
#
################################################################################
#
# Offline speech recognition for the keyboard's dictation key. elise does not
# link against libwhisper: SpeechController runs `whisper-cli` as a child
# process. That keeps a ~60 MB model out of the UI's address space, lets the
# engine or the model be swapped without rebuilding elise, and means a crash
# inside inference cannot take the interface down with it.
#
# Not in upstream Buildroot; packaged here in the Hermes external tree.

WHISPER_CPP_VERSION = 1.9.4
WHISPER_CPP_SITE = $(call github,ggml-org,whisper.cpp,v$(WHISPER_CPP_VERSION))
WHISPER_CPP_LICENSE = MIT
WHISPER_CPP_LICENSE_FILES = LICENSE
WHISPER_CPP_SUPPORTS_IN_SOURCE_BUILD = NO

# The weights are not in the source tree and are far too large for git. Fetch
# the model as a second download so Buildroot hashes it like any other source
# and the offline build (`make source`) still works.
#
# The constraint here is CPU latency, not image size — the image may grow, the
# Pi's four A76 cores may not. Measured on an x86 laptop, 3 threads, against
# whisper.cpp's own 11 s samples/jfk.wav:
#
#     base-q5_1  ( 56 MB)   2.9 s   -> 3.8x realtime
#     small-q5_1 (182 MB)  10.1 s   -> 1.1x realtime
#
# with all but indistinguishable transcripts on that clip. The Pi 5 is several
# times slower than that machine, which puts small at well under realtime there
# — a four second phrase would outlast anyone's patience, and dictation slower
# than typing is not dictation. base-q5_1 it is.
#
# small-q5_1 is genuinely better at Portuguese, so it stays the upgrade to make
# the day the numbers allow it: swap this line, update the hash, and confirm on
# the device with whisper-bench rather than by feel.
#
# Quantized rather than full precision at the same size class: q5_1 costs very
# little accuracy and *reduces* the memory traffic that limits throughput here,
# so it is faster as well as smaller.
WHISPER_CPP_MODEL = ggml-base-q5_1.bin
WHISPER_CPP_EXTRA_DOWNLOADS = \
	https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$(WHISPER_CPP_MODEL)

# GGML_NATIVE defaults ON and compiles with -march=native — the *build host's*
# arch. In a cross build that silently produces x86 instructions for an aarch64
# target, so it must be off. The Buildroot toolchain wrapper already passes the
# right -mcpu for the Cortex-A76.
#
# Static: the only consumer is the one CLI binary, so shared libwhisper/libggml
# would add SONAMEs and install rules for nothing.
#
# The server and the tests are not shipped; the SDL2-based examples (stream,
# command) stay off because nothing here needs live capture — elise does its own
# recording through Qt Multimedia and hands over a finished WAV.
WHISPER_CPP_CONF_OPTS = \
	-DGGML_NATIVE=OFF \
	-DGGML_OPENMP=OFF \
	-DBUILD_SHARED_LIBS=OFF \
	-DWHISPER_BUILD_TESTS=OFF \
	-DWHISPER_BUILD_SERVER=OFF \
	-DWHISPER_BUILD_EXAMPLES=ON \
	-DWHISPER_SDL2=OFF \
	-DWHISPER_CURL=OFF \
	-DWHISPER_ALL_WARNINGS=OFF \
	-DWHISPER_FATAL_WARNINGS=OFF

# SpeechController looks for ggml-*.bin under /usr/share/whisper.cpp; keep the
# two in step if this path ever moves.
define WHISPER_CPP_INSTALL_MODEL
	$(INSTALL) -d -m 0755 $(TARGET_DIR)/usr/share/whisper.cpp
	$(INSTALL) -D -m 0644 $(WHISPER_CPP_DL_DIR)/$(WHISPER_CPP_MODEL) \
		$(TARGET_DIR)/usr/share/whisper.cpp/$(WHISPER_CPP_MODEL)
endef
WHISPER_CPP_POST_INSTALL_TARGET_HOOKS += WHISPER_CPP_INSTALL_MODEL

# 1.9.4 installs its whole example suite regardless of WHISPER_BUILD_SERVER
# (verified: the binaries appear with the option set to OFF). Only whisper-cli
# is ever executed by elise. whisper-bench is kept deliberately — model choice
# above is a latency decision that has to be measured on the Pi itself, and
# that is the tool which measures it.
WHISPER_CPP_UNUSED_TOOLS = \
	whisper-server whisper-quantize \
	whisper-vad-speech-segments parakeet-cli parakeet-quantize

define WHISPER_CPP_PRUNE_TOOLS
	rm -f $(addprefix $(TARGET_DIR)/usr/bin/,$(WHISPER_CPP_UNUSED_TOOLS))
endef
WHISPER_CPP_POST_INSTALL_TARGET_HOOKS += WHISPER_CPP_PRUNE_TOOLS

$(eval $(cmake-package))
