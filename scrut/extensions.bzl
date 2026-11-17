_DEFAULT_VERSION = "0.5.0"

_RELEASE_URL = "https://github.com/facebookincubator/scrut/releases/download/v{version}/scrut-v{version}-{platform}.{archive}"

_PLATFORMS = {
    "linux-aarch64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "704cd54b42778dc85124739fdfaef75ac7cb1cf65c328a16f6e224c1b66021ba",
        strip_prefix = "scrut-linux-aarch64",
    ),
    "linux-x86_64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "5c373d077a73dc4a5d4b43f3474e0f443dc72fb42f89b312ef55f934e6e6ba15",
        strip_prefix = "scrut-linux-x86_64",
    ),
    "macos-aarch64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "033c6a5ebf189f85169a8f4095ef26a5a9d023ceabb20454c1a48f00b2f2a509",
        strip_prefix = "scrut-macos-aarch64",
    ),
    "macos-x86_64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "c966c34f2cd9738d97e2de57ec89bb414ec1c3aba0a99794846c6a540fd83198",
        strip_prefix = "scrut-macos-x86_64",
    ),
    "windows-x86_64": struct(
        archive = "zip",
        binary = "scrut.exe",
        sha256 = "3eb99edbf6ba3cf28208f1d0675b6bef5dbbb8ced3313bec35d4f978a828ef48",
        strip_prefix = "scrut-windows-x86_64",
    ),
}

def _normalize_os(name):
    name = name.lower()
    if name.startswith("linux"):
        return "linux"
    if name in ("darwin", "mac os", "mac os x", "macos", "osx"):
        return "macos"
    if name.startswith("windows"):
        return "windows"
    fail("scrut: unsupported operating system '{}'".format(name))

def _normalize_arch(arch):
    arch = arch.lower()
    if arch in ("amd64", "x64", "x86_64"):
        return "x86_64"
    if arch in ("aarch64", "arm64"):
        return "aarch64"
    fail("scrut: unsupported CPU architecture '{}'".format(arch))

def _scrut_binary_repo_impl(rctx):
    spec = _PLATFORMS[rctx.attr.platform]
    urls = rctx.attr.urls or [
        _RELEASE_URL.format(
            version = rctx.attr.version,
            platform = rctx.attr.platform,
            archive = spec.archive,
        ),
    ]
    sha256 = rctx.attr.sha256 or (spec.sha256 if rctx.attr.version == _DEFAULT_VERSION else "")
    if not sha256:
        fail("scrut: no known sha256 for version '{}' on {}; pass sha256 explicitly".format(
            rctx.attr.version,
            rctx.attr.platform,
        ))

    rctx.download_and_extract(
        url = urls,
        sha256 = sha256,
        strip_prefix = spec.strip_prefix,
    )
    rctx.file(
        "BUILD.bazel",
        'exports_files(["{}"], visibility = ["//visibility:public"])\n'.format(spec.binary),
    )

_scrut_binary_repo = repository_rule(
    implementation = _scrut_binary_repo_impl,
    attrs = {
        "platform": attr.string(mandatory = True, values = sorted(_PLATFORMS.keys())),
        "sha256": attr.string(),
        "urls": attr.string_list(),
        "version": attr.string(default = _DEFAULT_VERSION),
    },
)

_binary = tag_class(
    attrs = {
        "arch": attr.string(),
        "os": attr.string(),
        "sha256": attr.string(),
        "urls": attr.string_list(),
        "version": attr.string(default = _DEFAULT_VERSION),
    },
)

def _scrut_extension_impl(module_ctx):
    tag = None
    for mod in module_ctx.modules:
        for candidate in mod.tags.binary:
            if mod.is_root:
                tag = candidate
            elif tag == None:
                tag = candidate

    version = tag.version if tag else _DEFAULT_VERSION
    os_name = (tag.os if tag else "") or module_ctx.os.name
    arch = (tag.arch if tag else "") or module_ctx.os.arch
    platform = "{}-{}".format(_normalize_os(os_name), _normalize_arch(arch))
    if platform not in _PLATFORMS:
        fail("scrut: no prebuilt binary for {}; supported platforms: {}".format(
            platform,
            ", ".join(sorted(_PLATFORMS.keys())),
        ))

    _scrut_binary_repo(
        name = "scrut",
        platform = platform,
        sha256 = tag.sha256 if tag else "",
        urls = tag.urls if tag else [],
        version = version,
    )

scrut = module_extension(
    implementation = _scrut_extension_impl,
    tag_classes = {
        "binary": _binary,
    },
)
