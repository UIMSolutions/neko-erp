"""Optional Chromium regression on the disposable consumption HTTP test target."""
import os
import pathlib
from playwright.sync_api import sync_playwright, expect
from test_target import test_base_url

if not os.environ.get('NEKO_PG_DSN'):
    raise SystemExit('A disposable PostgreSQL backend is required')
origin = test_base_url()
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
tenant = 'use-' + uuid.uuid4().hex[:8]
call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), login('system'))
call('organizations', dict(id='team', name='Team', parent='', active=True), login(tenant))

with sync_playwright() as pwright:
    browser = pwright.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH'))
    page = browser.new_page()
    page.set_default_timeout(8000)
    page.route('**/*', lambda r: r.continue_() if r.request.url.startswith(origin + '/') else r.abort())
    page.goto(origin + '/apps/sustainability/')
    page.fill('[name=tenant]', tenant)
    page.fill('[name=user]', 'admin')
    page.fill('[name=password]', pw)
    page.press('[name=password]', 'Enter')
    for i, (period, amount) in enumerate([('2026-12','0,1'),('2026-12','0.2'),('2027-01','5')]):
        page.fill('#consPeriod',period)
        page.fill('#consMeter','<test>'+str(i))
        page.fill('#consAmount',amount)
        page.click('#consCreate button')
        expect(page.locator('#consDetails tbody tr')).to_have_count(i+1)
    expect(page.locator('#consDetails test')).to_have_count(0)
    expect(page.locator('#consTotals tbody tr')).to_have_count(2)
    page.select_option('#consYear','2026')
    expect(page.locator('#consTotals tbody tr')).to_have_count(1)
    text = page.locator('#consTotals tbody').inner_text().replace(',', '.')
    assert '0.300' in text and '—' in text and '2027' not in text
    browser.close()
print('Consumption UI passed')
