from pathlib import Path
import json, re, hashlib, difflib
root = Path(__file__).resolve().parents[2]
out = root / 'reports/m03'
def read(path):
    return path.read_text(encoding='utf-8-sig')
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest().upper()
runs = []
for path in sorted((out/'final').glob('tests-*.log')):
    raw = read(path)
    match = re.search(r'(\d+) checks[,;]\s*(\d+) failures', raw)
    if not match:
        raise RuntimeError(f'No result: {path}')
    runs.append(dict(name=path.stem, checks=int(match[1]), failures=int(match[2]), errors=len(re.findall(r'(?:SCRIPT ERROR:|^ERROR:)', raw, re.M)), warnings=len(re.findall(r'^WARNING:', raw, re.M)), log=path.relative_to(root).as_posix()))
assert len(runs) == 13 and sum(x['checks'] for x in runs) == 585
assert not any(x['failures'] or x['errors'] or x['warnings'] for x in runs)
for path in (out/'final').glob('*.log'):
    assert not re.search(r'SCRIPT ERROR:|ERROR:|WARNING:', read(path)), path
before = json.loads(read(out/'source-before.json'))
index = {x['path'].replace('\\','/'): x['sha256'] for x in before['files']}
changed = []
patch = []
for directory in ['scripts','scenes','resources','tests','tools','docs']:
    for path in sorted((root/directory).rglob('*')):
        if not path.is_file():
            continue
        rel = path.relative_to(root).as_posix()
        digest = sha(path)
        if digest == index.get(rel):
            continue
        status = 'modified' if rel in index else 'added'
        changed.append(dict(path=rel, status=status, sha256=digest))
        if path.suffix in ['.gd','.ps1','.tres','.tscn']:
            old_path = Path(before['backupPath'])/rel
            old = read(old_path) if old_path.exists() else ''
            patch.extend(difflib.unified_diff(old.splitlines(True),read(path).splitlines(True),fromfile='a/'+rel if old else '/dev/null',tofile='b/'+rel))
(out/'changed-files.json').write_text(json.dumps(changed,ensure_ascii=False,indent=2),encoding='utf-8')
(out/'source-changes.patch').write_text(''.join(patch),encoding='utf-8')
exe = root/'builds/M03/windows/ZeroBoundary.exe'
summary = dict(date='2026-11-03',engine='4.7.2.stable.official.ed1daf0bf',status='complete',checks=sum(x['checks'] for x in runs),failures=0,errors=0,warnings=0,baselineChecks=358,newChecks=227,runs=runs,
    resourceAudit=json.loads(read(out/'resource-audit.json')),protection=json.loads(read(out/'protection-final.json')),
    gpu=dict(checks=23,failures=0,errors=0,warnings=1,warning='WASAPI Unsupported number of channels: 12 (also in M02)',log='reports/m03/gpu-console.log',fixture='Original Weapon/Projectile/Enemy/Health; target HP500 and frozen AI; no production baseline changes',damage=[25,25,25,35,25],charges=[1,2,3,0,0]),
    export=dict(path=exe.relative_to(root).as_posix(),bytes=exe.stat().st_size,sha256=sha(exe),errors=0,warnings=0,mainSmokeExit=0,labSmokeExit=0,gui='F6 acquire/F7 equip/F8 unequip, mouse fire 30->29, R reload observed',guiWarningCount=1),
    review=dict(confirmedP2Found=3,closed=3,remainingP0=0,remainingP1=0,remainingP2=0,checks=50,includedInFormalTotal=True,log='reports/m03/review-green.log'),
    unverified=['人耳音效和音量平衡','长时间人工手感和完整人工通关','其他声卡/GPU/DPI设备矩阵','长时间内存分析器采样'],redEvidence=['reports/m03/red/resource.log','reports/m03/red/review.log'],
    failedExperiments=[dict(log='reports/m03/exported-lab-smoke.log',reason='Release模板禁用引擎场景路径覆盖',resolvedBy='-- --protocol-lab应用参数',finalLog='reports/m03/exported-lab-fixed-smoke.log')],
    notes=['red/protocol.log实际是早期1/0绿色，不作为RED证据','独立50项已加入正式585，不重复累计；GPU23项单独报告','最初误尝试不存在的console wrapper；实际直接启动ZeroBoundary.exe完成验证','M02报告内工程名称有笔误；实际工作目录以本报告为准'])
(out/'validation-summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(dict(checks=summary['checks'],failures=0,changedFiles=len(changed),exe=summary['export']),ensure_ascii=False,indent=2))
