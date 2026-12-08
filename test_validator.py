"""Test validator on fatimid.yaml"""
import sys
sys.path.insert(0, 'tools')
import yaml

with open('content/eras/fatimid.yaml') as f:
    data = yaml.safe_load(f)

from validator import check_map, check_clock, check_world_changes, validate_case

print("=== MAP CHECK ===")
errs = check_map(data.get('map', {}), data.get('npc_archetypes', []))
print('MAP ERRORS:', errs)

print("\n=== CLOCK CHECK ===")
errs2 = check_clock(data.get('clock', {}), data.get('map', {}))
print('CLOCK ERRORS:', errs2)

print("\n=== CASE VALIDATION ===")
result = validate_case(data.get('fallback_case', {}), [])
print('CASE VALIDATION RESULT:', result)
if hasattr(result, 'valid'):
    print('Valid:', result.valid)
elif isinstance(result, str):
    print('Result string:', result[:200] if len(result) > 200 else result)
elif isinstance(result, list):
    print('Errors:', result)
else:
    print('Unknown result type:', type(result))
