"""Optional Chromium regression on the same isolated PostgreSQL target as marketing_http."""
import os
import pathlib
from playwright.sync_api import sync_playwright, expect
from test_target import test_base_url

if not os.environ.get('NEKO_PG_DSN'):
    raise SystemExit('A disposable PostgreSQL backend is required')
origin = test_base_url()
exec(pathlib.Path(__file__).with_name('smoke.py').read_text().split("s=login('system')")[0])
tenant = 'browser-' + uuid.uuid4().hex[:8]
call('tenants', dict(id=tenant, name=tenant, password=pw, create=True), login('system'))
call('customers', dict(name='Alice <Test>', organization=''), login(tenant), 201)

with sync_playwright() as pwright:
    browser = pwright.chromium.launch(executable_path=os.environ.get('CHROMIUM_PATH'))
    page = browser.new_page()
    page.route('**/*', lambda r: r.continue_() if r.request.url.startswith(origin + '/') else r.abort())
    page.goto(origin + '/apps/marketing')
    page.fill('[name=tenant]', tenant)
    page.fill('[name=user]', 'admin')
    page.fill('[name=password]', pw)
    page.press('[name=password]', 'Enter')
    page.fill('#eventTitle', 'Workshop <Test>')
    page.fill('#eventDate', '2028-02-29')
    page.click('#marketingCreate button')
    page.click('#marketingRegister button')
    expect(page.locator('#marketingParticipants td').last).to_have_text('Alice <Test>')
    expect(page.locator('#marketingParticipants test')).to_have_count(0)
    expect(page.locator('#marketingRegister')).to_have_count(0)
    expect(page.locator('#error')).to_be_hidden()
    browser.close()
print('Marketing UI: creation, registration, escaping and list refresh passed')
