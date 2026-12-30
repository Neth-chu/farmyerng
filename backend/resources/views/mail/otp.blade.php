<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>FarmYerng code</title>
</head>
<body style="margin:0;padding:0;background:#FFFCF5;font-family:Arial,Helvetica,sans-serif;color:#536052;">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#FFFCF5;">
    <tr>
        <td align="center" style="padding:32px 16px;">
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:440px;background:#ffffff;border-radius:20px;border:1px solid #E5E9DF;">
                <tr>
                    <td style="padding:32px 28px;">
                        <p style="margin:0 0 4px;font-size:22px;font-weight:bold;color:#2E692F;">FarmYerng</p>
                        <p style="margin:0 0 24px;font-size:13px;">From the farm to your hands</p>
                        <p style="margin:0 0 8px;font-size:15px;color:#173C29;">Hello {{ $name }},</p>
                        <p style="margin:0 0 20px;font-size:15px;line-height:22px;">
                            {{ $isReset ? 'Use this code to reset your FarmYerng password:' : 'Use this code to verify your FarmYerng account:' }}
                        </p>
                        <p style="margin:0 0 20px;padding:16px;background:#EEF4E8;border-radius:14px;text-align:center;font-size:32px;font-weight:bold;letter-spacing:8px;color:#173C29;">{{ $code }}</p>
                        <p style="margin:0 0 8px;font-size:13px;line-height:20px;">The code expires in {{ $minutes }} minutes. Never share it with anyone; FarmYerng will never ask you for it.</p>
                        <p style="margin:0;font-size:13px;line-height:20px;">If you didn't request this, you can ignore this email.</p>
                    </td>
                </tr>
            </table>
        </td>
    </tr>
</table>
</body>
</html>
