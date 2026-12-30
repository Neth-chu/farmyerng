<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>FarmYerng · ABA PayWay</title>
<style>body{font:16px system-ui;background:#fffcf5;color:#21291e;margin:0;padding:32px 20px}main{max-width:440px;margin:12vh auto;text-align:center}button{background:#2e692f;color:white;border:0;border-radius:28px;padding:16px 28px;font:inherit;cursor:pointer}</style></head>
<body><main><h1>Secure payment</h1><p>Opening ABA PayWay. Return to FarmYerng after paying to confirm your order.</p>
<form id="payment" method="post" action="{{ $action }}">
@foreach($fields as $name => $value)<input type="hidden" name="{{ $name }}" value="{{ $value }}">@endforeach
<button type="submit">Continue to ABA PayWay</button></form>
<script>document.getElementById('payment').submit();</script></main></body></html>
