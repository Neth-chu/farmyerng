<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex">
    <title>Back to FarmYerng</title>
    <style>
        body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center;
               font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
               background: #FFFCF5; color: #536052; text-align: center; }
        main { padding: 32px 24px; max-width: 360px; }
        h1 { margin: 0 0 8px; font-size: 24px; color: #173C29; }
        p { margin: 0 0 24px; font-size: 15px; line-height: 1.5; }
        a.button { display: block; padding: 16px; border-radius: 999px; background: #2E692F;
                   color: #fff; font-weight: 600; text-decoration: none; }
    </style>
</head>
<body>
<main>
    <h1>You're signed in</h1>
    <p>Opening the FarmYerng app… If nothing happens, tap the button.</p>
    <a class="button" href="{{ $appLink }}">Open FarmYerng</a>
</main>
<script>window.location.replace(@json($appLink));</script>
</body>
</html>
