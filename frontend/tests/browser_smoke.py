import json
import tempfile
from pathlib import Path
from urllib.parse import urlparse
from playwright.sync_api import sync_playwright

BASE_URL = "http://127.0.0.1:5173"
ARTIFACTS = Path(tempfile.gettempdir())

movie = {
    "id": 1,
    "title": "星际穿越",
    "poster": "https://picsum.photos/300/400",
    "rating": 9.4,
    "genre": "科幻",
    "duration": 169,
    "director": "克里斯托弗·诺兰",
    "actors": "马修·麦康纳",
    "releaseDate": "2026-10-01",
    "status": "SHOWING",
    "synopsis": "跨越时空的旅程。",
}
schedule = {
    "scheduleId": 10,
    "startTime": "19:00:00",
    "hallName": "1号厅",
    "price": 39.9,
    "availableCount": 6,
}
order = {
    "id": 99,
    "orderNo": "a" * 32,
    "movieTitle": movie["title"],
    "hallName": "1号厅",
    "showDate": "2026-10-30",
    "startTime": "19:00:00",
    "seats": [{"row": 1, "col": 1, "price": 39.9}],
    "totalPrice": 39.9,
    "status": "PENDING",
    "payRemainingSeconds": 900,
    "refundRemainingSeconds": 0,
}


def response(route, data, status=200):
    route.fulfill(status=status, content_type="application/json", body=json.dumps({"code": 200, "msg": "ok", "data": data}))


def run():
    console_errors = []
    create_calls = []
    pay_calls = []
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={"width": 1280, "height": 900})
        context.add_init_script("""
          sessionStorage.setItem('cinema_token', 'browser-test-token');
          sessionStorage.setItem('cinema_user', JSON.stringify({id: 7, username: 'browser', role: 'USER', nickname: '验收用户'}));
        """)
        page = context.new_page()
        page.on("console", lambda message: console_errors.append(message.text) if message.type == "error" else None)

        def api(route):
            path = urlparse(route.request.url).path
            method = route.request.method
            if path == "/api/movies":
                return response(route, {"records": [movie], "total": 1, "page": 1, "size": 10})
            if path == "/api/extras/recommend":
                return response(route, [movie])
            if path == "/api/movies/1":
                return response(route, movie)
            if path == "/api/movies/1/schedules":
                return response(route, [schedule])
            if path == "/api/seats/10":
                return response(route, {
                    "price": 39.9,
                    "hallName": "1号厅",
                    "rows": 2,
                    "cols": 3,
                    "seats": [
                        {"row": 1, "col": 1, "status": "AVAILABLE"},
                        {"row": 1, "col": 2, "status": "LOCKED"},
                        {"row": 1, "col": 3, "status": "SOLD"},
                    ],
                })
            if path == "/api/orders" and method == "POST":
                create_calls.append(route.request.post_data)
                return response(route, {"orderId": 99, "orderNo": "a" * 32, "totalPrice": 39.9, "payRemainingSeconds": 900})
            if path == "/api/orders/99":
                return response(route, order)
            if path == "/api/orders/100":
                return response(route, {**order, "id": 100, "orderNo": "b" * 32, "movieTitle": "新订单"})
            if path == "/api/orders/99/pay":
                pay_calls.append(route.request.post_data)
                return response(route, {"orderId": 99, "status": "PAID", "totalPrice": 39.9})
            if path == "/api/orders":
                return response(route, {"records": [order], "total": 1, "page": 1, "size": 10})
            return response(route, {})

        page.route(f"{BASE_URL}/api/**", api)
        page.goto(BASE_URL)
        page.wait_for_load_state("networkidle")
        page.locator("button.movie-card").first.wait_for()
        assert page.locator("button.movie-card").count() == 2, page.locator("body").inner_text()
        page.screenshot(path=ARTIFACTS / ".browser-home.png", full_page=True)

        page.get_by_role("button", name="查看《星际穿越》详情").first.click()
        page.get_by_role("button", name="选座").wait_for()
        page.get_by_role("button", name="选座").click()
        seat = page.get_by_role("button", name="1排1座，可选")
        seat.wait_for()
        seat.click()
        page.get_by_role("button", name="确认下单").evaluate("button => { button.click(); button.click(); }")
        page.get_by_role("button", name="模拟支付").wait_for()
        assert len(create_calls) == 1
        assert page.locator(".countdown").inner_text() == "15:00"

        page.get_by_role("button", name="模拟支付").evaluate("button => { button.click(); button.click(); }")
        page.get_by_text("支付成功", exact=True).last.wait_for()
        assert len(pay_calls) == 1

        page.goto(f"{BASE_URL}/pay/100")
        page.wait_for_load_state("networkidle")
        page.locator(".order-card").wait_for()
        assert "新订单" in page.locator(".order-card").inner_text()
        assert "b" * 32 in page.locator(".order-card").inner_text()

        page.set_viewport_size({"width": 375, "height": 812})
        page.goto(BASE_URL)
        page.wait_for_load_state("networkidle")
        assert page.evaluate("document.documentElement.scrollWidth <= window.innerWidth")
        page.screenshot(path=ARTIFACTS / ".browser-mobile.png", full_page=True)
        assert not console_errors, console_errors
        print("Browser smoke passed: home -> detail -> seat -> create -> pay; duplicate submits=1; dynamic order route; mobile overflow=none")
        browser.close()


if __name__ == "__main__":
    run()
