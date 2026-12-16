from pathlib import Path
import hashlib, subprocess, shutil, zipfile, json, tempfile, re
def git(*args):
    return subprocess.check_output(["git", "-c", "safe.directory="+Path.cwd().as_posix(), *args])
rev=git("rev-parse","origin/gh-pages").decode().strip()
folders=["series-01","pilot-01","pilot-02","pilot-03","pilot-04","silk-fjord","amber-forest"]
root=Path("build/waters-release/build/web")
version=json.loads((root/"version.json").read_text())
assert (version["version"],version["build_number"])==("0.3.1","3")
assert '<base href="/jellyfish-friends/">' in (root/"index.html").read_text(encoding="utf8")
assert (root/".nojekyll").exists()
assert not any(re.search(r'waters-start|sandy-01|play\.json|analysis\.json|design-archive',str(x)) for x in root.rglob('*'))
boot=(root/"flutter_bootstrap.js").read_text(encoding="utf8")
assert all(x in boot for x in ["mainWasmPath","mainJsPath","useLocalCanvasKit"])
assert "waters-start" not in (root/"index.html").read_text(encoding="utf8")
out=Path(tempfile.mkdtemp(prefix="web-031-",dir="build"))
dest=out/"jellyfish-friends"
shutil.copytree(root,dest)
archive=out/"previous.zip"
git("-c","core.autocrlf=false","archive","--format=zip","-0","--output="+str(archive),rev,"--",*folders)
with zipfile.ZipFile(archive) as z:
    for name in z.namelist():
        if name.split('/')[0] in folders and not name.endswith('/'):
            assert not (dest/name).exists()
            z.extract(name,dest)
def blob(p):
    b=p.read_bytes()
    return hashlib.sha1(('blob %d\0'%len(b)).encode()+b).hexdigest()
expected={s.split('\t')[1]:s.split()[2] for s in git("ls-tree","-r",rev,"--",*folders).decode().splitlines()}
actual={p.relative_to(dest).as_posix():blob(p)for d in folders for p in (dest/d).rglob('*') if p.is_file()}
assert expected==actual and all(any(k.startswith(d+'/') for k in actual)for d in folders)
print(out,len(actual),rev,flush=True)
