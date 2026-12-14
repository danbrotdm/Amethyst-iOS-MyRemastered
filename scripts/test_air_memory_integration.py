"""Source guards ensure portable heap policy actually controls JVM launch."""
from pathlib import Path
import sys
root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
preferences = (root / 'Natives/LauncherPreferences.m').read_text()
launcher = (root / 'Natives/JavaLauncher.m').read_text()
policy = (root / 'Natives/PLAirMemoryPolicy.h').read_text()
budget = preferences[preferences.index('static int ame173_safeHeapCeilingMB'):preferences.index('#pragma mark Download source migration')]
assert 'cachedCeilingMB' not in budget
assert 'os_proc_available_memory()' in budget and 'TASK_VM_INFO_REV1_COUNT' in budget
assert 'airMemoryHeapCeilingMB(availableMB, footprintMB, footprintKnown, deviceMB)' in budget
assert 'airMemoryRequestedMB(requestedMB, deviceMB)' in budget
assert budget.index('#if TARGET_OS_SIMULATOR') < budget.index('deviceMB * 6 / 10') < budget.index('#endif')
assert 'setPref' not in budget
preflight = launcher[launcher.index('int requestedHeapMB = ame141_currentLaunchAllocMem()'):launcher.index('int margc = -1;', launcher.index('int requestedHeapMB = ame141_currentLaunchAllocMem()'))]
assert 'requestedHeapMB < AirMinimumHeapMB' in preflight
assert 'airMemoryFindReservableHeapMB(requestedHeapMB, airProbeHeapMB, NULL)' in preflight
assert 'if (allocmem == 0)' in preflight and preflight.count('return 1;') == 2
assert 'NMToast showMessage:message' in preflight
assert 'PUSH_MARGV_FORMAT(@"-Xmx%dM", allocmem);' in launcher
assert launcher.index('int allocmem = airMemoryFindReservableHeapMB') < launcher.index('PUSH_MARGV_FORMAT(@"-Xmx%dM", allocmem)')
assert 'return error == ENOMEM ? AirHeapProbeTrySmaller : AirHeapProbeFatal' in launcher
assert 'if (munmap(map, size) != 0)' in launcher
assert 'setPref' not in preflight
assert 'AirMinimumRemainingNativeMB = 1024' in policy
print('Fresh memory budgets, safe abort, VA retry and launch-local Xmx integration passed')
