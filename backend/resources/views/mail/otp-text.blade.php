Hello {{ $name }},

{{ $isReset ? 'Use this code to reset your FarmYerng password:' : 'Use this code to verify your FarmYerng account:' }}

{{ $code }}

The code expires in {{ $minutes }} minutes. Never share it with anyone; FarmYerng will never ask you for it.

If you didn't request this, you can ignore this email.
