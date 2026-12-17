from pathlib import Path
import subprocess

base = Path(__file__).parent
exports = {
    l.split()[1]
    for l in (base / 'dev/Module.symvers').read_text().splitlines()
    if l.split()[2] == 'vmlinux'
}

def info(f, key):
    return subprocess.check_output(['modinfo', '-F', key, f], text=True).strip()

def nm(f):
    return subprocess.check_output(['llvm-nm-20', f], text=True).splitlines()

ref_vermagic = (base / 'dev/include/config/kernel.release').read_text().strip()
cert_serial = subprocess.check_output(
    ['openssl', 'x509', '-inform', 'DER', '-in', str(base / 'dev/certs/signing_key.x509'), '-noout', '-subject_hash'],
    text=True
).strip()

for f in sorted((base / 'dlkm/lib/modules').glob('*.ko')):
    needs = {l.split()[1] for l in nm(f) if l.split()[:1] == ['U']}
    others = set()
    for name in filter(None, info(f, 'depends').split(',')):
        dep_ko = f.with_name(name.replace('_', '-') + '.ko')
        if not dep_ko.exists():
            dep_ko = f.with_name(name + '.ko')
        others.update(
            l.split()[-1][len('__ksymtab_'):]
            for l in nm(dep_ko)
            if '__ksymtab_' in l.split()[-1]
        )
    missing = sorted(needs - exports - others)
    vm = info(f, 'vermagic')
    sig_key = info(f, 'sig_key')
    sig_hash = info(f, 'sig_hashalgo')
    print(f"{f.name:20s} | release_match={vm.startswith(ref_vermagic + ' ')} | sig={sig_hash} ({sig_key[:14]}...) | imports={len(needs)} | missing={missing}")
    assert vm.startswith(ref_vermagic + ' '), f"vermagic mismatch on {f.name}: {vm} vs {ref_vermagic}"
    assert sig_key and sig_hash == 'sha512', f"missing sha512 signature on {f.name}"
    assert not missing, f"unresolved symbols in {f.name}: {missing}"
