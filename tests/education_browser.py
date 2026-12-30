"""Optional Chromium regression on the disposable education HTTP test target."""
import os
import pathlib
from playwright.sync_api import sync_playwright, expect
from test_target import test_base_url

if not os.environ.get('NEKO_PG_DSN'):
    raise SystemExit('A disposable PostgreSQL backend is required')
origin = test_base_url()
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
tenant = 'edu-' + uuid.uuid4().hex[:8]
call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), login('system'))
call('organizations', dict(id='team', name='Team', parent='', active=True), login(tenant))

with sync_playwright() as pwright:
    browser = pwright.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH'))
    page = browser.new_page()
    page.set_default_timeout(8000)
    page.route('**/*', lambda r: r.continue_() if r.request.url.startswith(origin + '/') else r.abort())
    page.goto(origin + '/apps/educations/')
    page.fill('[name=tenant]', tenant)
    page.fill('[name=user]', 'admin')
    page.fill('[name=password]', pw)
    page.press('[name=password]', 'Enter')
    for field, value in dict(person='001', qualification='First aid <test>', certificate='C1',
                             starts='2000-01-01', ends='2001-01-01').items():
        page.fill('#edu-' + field, value)
    page.click('#eduCreate button')
    expect(page.locator('#eduList')).to_contain_text('First aid <test>')
    expect(page.locator('#eduList test')).to_have_count(0)
    page.select_option('#eduFilter', 'expiring')
    expect(page.locator('#eduList tbody tr')).to_have_count(0)
    page.select_option('#eduFilter', 'expired')
    expect(page.locator('#eduList tbody tr')).to_have_count(1)
    browser.close()
print('Education UI checks passed')
