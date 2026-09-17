################################################################################
#
# hermes-music
#
# Ships the daemon as Python source files. Runtime dependencies are split:
#
# - Wheels that ship native code (fastapi, uvicorn, pydantic-core, …) come
#   from the corresponding Buildroot package selections, so they are
#   cross-compiled for aarch64 and end up under /usr/lib/python3.x/
#   site-packages on the target.
#
# - Pure-Python deps that Buildroot doesn't package (yt-dlp, ytmusicapi,
#   spotipy, diskcache) are installed at build time using the host pip
#   into the target's site-packages with --no-deps. They contain no
#   compiled extensions, so they're portable as-is.
#
# This removes the old first-boot bootstrap that ran pip on the Pi and
# cost ~45 s on a fresh image.
#
################################################################################

HERMES_MUSIC_VERSION = 0.1.0
HERMES_MUSIC_SITE        = $(BR2_EXTERNAL_HERMES_PATH)/src/hermes-music
HERMES_MUSIC_SITE_METHOD = local

HERMES_MUSIC_DEPENDENCIES = \
	python3 \
	python-aiofiles \
	python-dotenv \
	python-fastapi \
	python-httpx \
	python-pydantic \
	python-pydantic-settings \
	python-requests \
	python-spotipy \
	python-starlette \
	python-uvicorn \
	python-yt-dlp \
	python-ytmusicapi \
	python-diskcache

# The daemon's imports, checked against what actually landed in the target.
# Buildroot's python3 drops optional stdlib modules unless something selects
# them, and nothing on the build machine can import aarch64 bytecode — so the
# check is on the files (.py or .pyc: bytecode is compiled at target-finalize,
# after this runs). A missing one fails the build here instead of
# crash-looping the service on the Pi, as a missing xml module once did.
HERMES_MUSIC_STDLIB_CHECK = \
	xml/etree/ElementTree.py* \
	lib-dynload/pyexpat.cpython-*.so \
	sqlite3/__init__.py* \
	lib-dynload/_sqlite3.cpython-*.so \
	ssl.py* \
	lib-dynload/_ssl.cpython-*.so \
	lib-dynload/zlib.cpython-*.so \
	lib-dynload/unicodedata.cpython-*.so

HERMES_MUSIC_PACKAGE_CHECK = \
	yt_dlp ytmusicapi spotipy fastapi uvicorn httpx pydantic \
	pydantic_settings requests starlette aiofiles dotenv diskcache

define HERMES_MUSIC_CHECK_RUNTIME
	@for py in $(TARGET_DIR)/usr/lib/python3.*; do \
		for f in $(HERMES_MUSIC_STDLIB_CHECK); do \
			ls $$py/$$f >/dev/null 2>&1 || { \
				echo "hermes-music: target python lacks $$f (enable the python3 option)"; exit 1; }; \
		done; \
		for p in $(HERMES_MUSIC_PACKAGE_CHECK); do \
			ls -d $$py/site-packages/$$p >/dev/null 2>&1 || { \
				echo "hermes-music: $$p is not installed in the target site-packages"; exit 1; }; \
		done; \
	done
endef
HERMES_MUSIC_POST_INSTALL_TARGET_HOOKS += HERMES_MUSIC_CHECK_RUNTIME

define HERMES_MUSIC_INSTALL_TARGET_CMDS
	# Daemon sources (the entry point + modules).
	mkdir -p $(TARGET_DIR)/usr/share/hermes-music
	cp -a $(@D)/main.py             $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/config.py           $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/downloader.py       $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/history.py          $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/resolver.py         $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/requirements.txt    $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/api                 $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/auth                $(TARGET_DIR)/usr/share/hermes-music/
	cp -a $(@D)/providers           $(TARGET_DIR)/usr/share/hermes-music/

	# systemd unit.
	$(INSTALL) -D -m 0644 $(HERMES_MUSIC_PKGDIR)/hermes-music.service \
		$(TARGET_DIR)/usr/lib/systemd/system/hermes-music.service
endef

define HERMES_MUSIC_INSTALL_INIT_SYSTEMD
	# The .wants dir is not guaranteed to exist yet: whether it does depends
	# on which package happened to run first, so the symlink cannot rely on it.
	mkdir -p $(TARGET_DIR)/etc/systemd/system/multi-user.target.wants
	ln -sf /usr/lib/systemd/system/hermes-music.service \
		$(TARGET_DIR)/etc/systemd/system/multi-user.target.wants/hermes-music.service
endef

$(eval $(generic-package))
