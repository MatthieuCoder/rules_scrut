_DEFAULT_VERSION = "0.5.2"

_RELEASE_URL = "https://github.com/facebookincubator/scrut/releases/download/v{version}/scrut-v{version}-{platform}.{archive}"

_PLATFORMS = {
    "linux-aarch64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "52421006f9ae0a4cf3776201bc24e65987b60d3fac892122a3e65f5a3f66fe5b",
        strip_prefix = "scrut-linux-aarch64",
    ),
    "linux-x86_64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "f3a03d2e59f8ed98d46facba50d14470f85ceb3d1ea30e990d3195895e516e36",
        strip_prefix = "scrut-linux-x86_64",
    ),
    "macos-aarch64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "c06794f84f7695c9c0448093f17ed7c7b38074dee2d086aeae8f4e92fa3a120e",
        strip_prefix = "scrut-macos-aarch64",
    ),
    "macos-x86_64": struct(
        archive = "tar.gz",
        binary = "scrut",
        sha256 = "d4c418727ddbe7430402e7eb71e0c8e00a6ed1fbf3c00c1987172c2acb8f963f",
        strip_prefix = "scrut-macos-x86_64",
    ),
    "windows-x86_64": struct(
        archive = "zip",
        binary = "scrut.exe",
        sha256 = "a4d2a3e925dc21a97f60af4cdace5cfc7a671f9e1ce8488f3c64fc44108a5b76",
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
