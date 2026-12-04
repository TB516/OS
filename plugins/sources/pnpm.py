"""BuildStream source plugin for staging npm tarballs from pnpm-lock.yaml.

Reads a pnpm v9 lockfile staged by an earlier source (such as ``git_repo``),
filters optional platform packages for the target ``os``/``cpu``/``libc``,
downloads and verifies each npm registry ``.tgz`` against its SRI integrity
hash, and stages the raw tarballs into ``tarballs-dir`` so ``pnpm store add``
and ``pnpm install --offline --frozen-lockfile`` can run without network access.
"""

import base64
import binascii
import hashlib
import os
import shutil
import urllib.error
import urllib.request

import yaml
from buildstream import Source, SourceError, SourceFetcher, SourceInfoMedium, SourceVersionType, utils


def _matches_platform(constraints, target):
    """Evaluate an npm os/cpu/libc constraint list against a target value."""
    if not constraints:
        return True

    positives = [c for c in constraints if not c.startswith("!")]
    negatives = [c[1:] for c in constraints if c.startswith("!")]

    if target in negatives:
        return False
    if positives and target not in positives:
        return False
    return True


def _parse_integrity(integrity):
    """Parse an SRI string like 'sha512-<base64>' into (algo, expected_bytes, hex)."""
    if "-" not in integrity:
        raise SourceError(f"Malformed integrity hash '{integrity}': expected '<algo>-<base64>'")

    algo, b64_digest = integrity.split("-", 1)
    if algo not in hashlib.algorithms_available:
        raise SourceError(f"Unsupported integrity hash algorithm '{algo}' in '{integrity}'")

    try:
        raw = base64.b64decode(b64_digest, validate=True)
    except (binascii.Error, ValueError) as e:
        raise SourceError(f"Malformed base64 in integrity hash '{integrity}': {e}") from e

    return algo, raw, raw.hex()


class NpmPackage(SourceFetcher):
    """Per-package fetcher for a single npm registry tarball."""

    def __init__(self, pnpm_source, name, version, integrity):
        super().__init__()
        self.pnpm = pnpm_source
        self.name = name
        self.version = str(version)
        self.integrity = integrity
        self._algo, self._expected_digest, self._digest_hex = _parse_integrity(integrity)
        self.mark_download_url(pnpm_source.url)

    def fetch(self, alias_override=None, **kwargs):
        if self.is_cached():
            return

        url = self._get_url(alias_override)
        with self.pnpm.timed_activity(f"Downloading: {url}", silent_nested=True):
            self._download(url)

    def get_source_info(self):
        url = self._get_url()
        return self.pnpm.create_source_info(
            url,
            SourceInfoMedium.REMOTE_FILE,
            SourceVersionType.INDEXED_VERSION,
            self.version,
            version_guess=self.version,
            extra_data={"ecosystem": "npm"},
        )

    def stage(self, tarballs_dir):
        mirror_file = self._get_mirror_file()
        filename = f"{self.name.replace('/', '__')}-{self.version}.tgz"
        dest = os.path.join(tarballs_dir, filename)
        try:
            os.link(mirror_file, dest)
        except OSError:
            shutil.copyfile(mirror_file, dest)

    def is_cached(self):
        return os.path.isfile(self._get_mirror_file())

    def _get_url(self, alias=None):
        short_name = self.name.split("/")[-1]
        path = f"{self.name}/-/{short_name}-{self.version}.tgz"
        return self.pnpm.translate_url(
            self.pnpm.url,
            suffix=path,
            alias_override=alias,
        )

    def _get_mirror_dir(self):
        return os.path.join(
            self.pnpm.get_mirror_directory(),
            utils.url_directory_name(self.pnpm.url),
            *self.name.split("/"),
            self.version,
        )

    def _get_mirror_file(self):
        return os.path.join(self._get_mirror_dir(), f"{self._algo}-{self._digest_hex}.tgz")

    def _download(self, url):
        request = urllib.request.Request(url)
        request.add_header("Accept", "*/*")
        request.add_header("User-Agent", "BuildStream/2")

        with self.pnpm.tempdir() as td:
            local_file = os.path.join(td, "package.tgz")
            hasher = hashlib.new(self._algo)

            try:
                with urllib.request.urlopen(request, timeout=60) as response:
                    content_length = response.info().get("Content-Length")
                    bytes_read = 0
                    with open(local_file, "wb") as dest:
                        while True:
                            chunk = response.read(65536)
                            if not chunk:
                                break
                            dest.write(chunk)
                            hasher.update(chunk)
                            bytes_read += len(chunk)

                    if content_length and bytes_read < int(content_length):
                        raise SourceError(
                            f"{self.pnpm}: Partial download for {url}: "
                            f"{bytes_read}/{content_length} bytes",
                            temporary=True,
                        )
            except (urllib.error.URLError, OSError) as e:
                raise SourceError(
                    f"{self.pnpm}: Error downloading {url}: {e}",
                    temporary=True,
                ) from e

            actual_digest = hasher.digest()
            if actual_digest != self._expected_digest:
                actual_b64 = base64.b64encode(actual_digest).decode("ascii")
                raise SourceError(
                    f"{self.pnpm}: Integrity mismatch for {url}: "
                    f"got '{self._algo}-{actual_b64}', expected '{self.integrity}'"
                )

            os.makedirs(self._get_mirror_dir(), exist_ok=True)
            shutil.move(local_file, self._get_mirror_file())


class PnpmSource(Source):
    """BuildStream Source plugin for pnpm v9 lockfiles."""

    BST_MIN_VERSION = "2.5"
    BST_REQUIRES_PREVIOUS_SOURCES_TRACK = True

    def configure(self, node):
        self.original_url = node.get_str("url", "https://registry.npmjs.org/")
        self.pnpm_lock = node.get_str("pnpm-lock", "pnpm-lock.yaml")
        self.tarballs_dir = node.get_str("tarballs-dir", ".pnpm-tarballs")
        self.target_os = node.get_str("os", "linux")
        self.target_cpu = node.get_str("cpu", "x64")
        self.target_libc = node.get_str("libc", "glibc")

        self.url = self.original_url
        if not self.url.endswith(":") and not self.url.endswith("/"):
            self.url += "/"

        node.validate_keys(
            Source.COMMON_CONFIG_KEYS
            + ["url", "ref", "pnpm-lock", "tarballs-dir", "os", "cpu", "libc"]
        )

        self.mark_download_url(self.url)
        self.load_ref(node)

    def preflight(self):
        pass

    def get_unique_key(self):
        return [
            self.original_url,
            self.pnpm_lock,
            self.tarballs_dir,
            self.target_os,
            self.target_cpu,
            self.target_libc,
            self.ref,
        ]

    def is_resolved(self):
        return self.ref is not None

    def is_cached(self):
        return all(pkg.is_cached() for pkg in self.packages)

    def load_ref(self, node):
        ref = node.get_sequence("ref", None)
        self._recompute_packages(ref)

    def get_ref(self):
        return self.ref

    def set_ref(self, ref, node):
        node["ref"] = ref
        self._recompute_packages(node.get_sequence("ref"))

    def track(self, *, previous_sources_dir):
        lockfile = os.path.join(previous_sources_dir, self.pnpm_lock)
        try:
            with open(lockfile, "r", encoding="utf-8") as f:
                lock = yaml.safe_load(f)
        except FileNotFoundError as e:
            raise SourceError(
                f"{self}: Failed to find lockfile at '{self.pnpm_lock}'",
                detail="Place the pnpm source after the source that stages pnpm-lock.yaml.",
            ) from e
        except yaml.YAMLError as e:
            raise SourceError(f"{self}: Malformed YAML in '{self.pnpm_lock}': {e}") from e

        if not isinstance(lock, dict):
            raise SourceError(f"{self}: Unexpected lockfile structure in '{self.pnpm_lock}'")

        lockfile_version = str(lock.get("lockfileVersion", ""))
        if not lockfile_version.startswith("9."):
            raise SourceError(
                f"{self}: Unsupported pnpm lockfileVersion '{lockfile_version}' (expected 9.x)"
            )

        packages = lock.get("packages") or {}
        new_ref = []
        for pkg_key, info in packages.items():
            info = info or {}
            if not (
                _matches_platform(info.get("os"), self.target_os)
                and _matches_platform(info.get("cpu"), self.target_cpu)
                and _matches_platform(info.get("libc"), self.target_libc)
            ):
                continue

            if "@" not in pkg_key or pkg_key.startswith("@") and pkg_key.count("@") < 2:
                raise SourceError(f"{self}: Cannot parse package key '{pkg_key}'")

            name, version = pkg_key.rsplit("@", 1)
            resolution = info.get("resolution") or {}
            integrity = resolution.get("integrity")

            extra_res_keys = set(resolution.keys()) - {"integrity"}
            if not integrity or extra_res_keys:
                raise SourceError(
                    f"{self}: Package '{pkg_key}' uses unsupported resolution {resolution!r}; "
                    "only standard npm registry tarballs with SRI integrity hashes are supported."
                )

            _parse_integrity(integrity)
            new_ref.append(
                {
                    "name": name,
                    "version": version,
                    "integrity": integrity,
                }
            )

        new_ref.sort(key=lambda p: (p["name"], p["version"]))
        return new_ref

    def stage(self, directory):
        tarballs_dir = os.path.join(directory, self.tarballs_dir)
        os.makedirs(tarballs_dir, exist_ok=True)
        for pkg in self.packages:
            pkg.stage(tarballs_dir)

    def get_source_fetchers(self):
        return self.packages

    def _recompute_packages(self, ref):
        if ref is None:
            self.ref = None
            self.packages = []
            return

        packages = []
        for entry in ref:
            entry.validate_keys(["name", "version", "integrity"])
            packages.append(
                NpmPackage(
                    self,
                    entry.get_str("name"),
                    entry.get_str("version"),
                    entry.get_str("integrity"),
                )
            )
        self.ref = ref.strip_node_info()
        self.packages = packages


def setup():
    return PnpmSource
