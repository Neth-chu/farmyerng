@props(['name' => 'grid'])
@php
    $paths = [
        'grid' => 'M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z',
        'bag' => 'M5 7h14l1 14H4L5 7z M9 8V5a3 3 0 0 1 6 0v3',
        'box' => 'M12 3 3 7.5v9L12 21l9-4.5v-9L12 3z M3 7.5l9 4.5 9-4.5 M12 12v9 M7.5 5.25l9 4.5',
        'leaf' => 'M20 3C9 2 3 7 5 15c8 5 16-1 15-12z M3 21 15 9',
        'users' => 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2 M16 3a4 4 0 0 1 0 8 M22 21v-2a4 4 0 0 0-3-3.87 M13 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0',
        'tag' => 'M20 13 11 22 2 13V3h10l8 8v2z M7 7h.01',
        'arrow' => 'M5 12h14 M13 6l6 6-6 6',
        'search' => 'M21 21l-5-5 M18 10a8 8 0 1 1-16 0 8 8 0 0 1 16 0',
        'calendar' => 'M4 5h16v16H4z M16 3v4 M8 3v4 M4 11h16',
        'wallet' => 'M20 8H4V4h15 M4 8v12h17V8H4 M16 12h5v4h-5z',
        'logout' => 'M9 21H4V3h5 M10 12h11 M17 8l4 4-4 4',
        'lock' => 'M5 10h14v11H5z M8 10V6a4 4 0 0 1 8 0v4 M12 14v3',
        'plus' => 'M12 5v14 M5 12h14',
        'edit' => 'm16 3 5 5-12 12-6 1 1-6L16 3z M13 6l5 5',
        'check' => 'M5 12l4 4L19 6',
        'menu' => 'M4 6h16 M4 12h16 M4 18h16',
    ];
@endphp
<svg {{ $attributes->merge(['class' => 'icon']) }} viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="{{ $paths[$name] ?? $paths['grid'] }}"/></svg>
