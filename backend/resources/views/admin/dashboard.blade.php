<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="robots" content="noindex, nofollow">
    <title>{{ ucfirst($section) }} · FarmYerng Admin</title>
    <link rel="stylesheet" href="{{ asset('admin/dashboard.css') }}">
    <script src="{{ asset('admin/dashboard.js') }}" defer></script>
</head>
<body>
<a class="skip-link" href="#main">Skip to content</a>
<aside class="sidebar" id="sidebar">
    <a class="brand" href="{{ route('admin.home') }}"><span class="brand-mark"><x-admin-icon name="leaf" /></span>FarmYerng<span class="brand-dot">.</span></a>
    <span class="workspace-label">ADMIN WORKSPACE</span>
    <nav aria-label="Main navigation">
        @foreach (['overview' => ['grid', 'Overview'], 'orders' => ['bag', 'Orders'], 'products' => ['box', 'Products'], 'categories' => ['tag', 'Categories'], 'farmers' => ['users', 'Farmers']] as $key => [$icon, $label])
            <a class="nav-item {{ $section === $key ? 'active' : '' }}" @if($section === $key) aria-current="page" @endif href="{{ $key === 'overview' ? route('admin.home') : ($admin ? route('admin.section', $key) : '#admin-sign-in') }}">
                <x-admin-icon :name="$icon" />{{ $label }}
                @if($key === 'orders' && $admin && isset($pendingCount) && $pendingCount > 0)<span class="nav-count">{{ $pendingCount }}</span>@endif
            </a>
        @endforeach
    </nav>
    <div class="sidebar-bottom">
        <div class="grow-card"><x-admin-icon name="leaf" /><strong>Good things grow here.</strong><p>Supporting local farmers.<br>Connecting our communities.</p><span>Grown with care <span aria-hidden="true">↗</span></span></div>
        <div class="account"><span class="avatar">{{ $admin ? mb_strtoupper(mb_substr(auth()->user()->name, 0, 1)) : 'FY' }}</span><div><strong>{{ $admin ? auth()->user()->name : 'Your workspace' }}</strong><small>{{ $admin ? 'Administrator' : 'Sign in to get started' }}</small></div>
        @if($admin)<form method="post" action="{{ route('admin.logout') }}">@csrf<button class="icon-button" aria-label="Sign out"><x-admin-icon name="logout" /></button></form>@endif</div>
    </div>
</aside>
<div class="page">
    <header class="topbar">
        <button class="icon-button mobile-menu" aria-label="Toggle navigation" aria-expanded="false" aria-controls="sidebar" id="menu-toggle"><x-admin-icon name="menu" /></button>
        <div class="breadcrumb">Workspace <span>/</span> <strong>{{ ucfirst($section) }}</strong></div>
        <div class="topbar-right"><span class="connection"><i></i>{{ $admin ? 'Live marketplace' : 'Admin workspace' }}</span><span class="topbar-divider"></span><span class="mini-avatar">FY</span></div>
    </header>
    <main id="main">
        @if(session('status'))<div class="notice success" role="status"><x-admin-icon name="check" />{{ session('status') }}</div>@endif
        @if($errors->any())<div class="notice error" role="alert"><strong>Please check the following:</strong><ul>@foreach($errors->all() as $error)<li>{{ $error }}</li>@endforeach</ul></div>@endif
        <div class="page-heading"><div><div class="eyebrow">YOUR MARKETPLACE, CONNECTED</div><h1>{{ $section === 'overview' ? 'Let’s grow something good.' : ucfirst($section) }}</h1><p>{{ ['overview' => 'A fresh perspective on your farms, orders, and community.', 'products' => 'The freshest listings, from farm to customer.', 'categories' => 'Make every harvest easy to discover.', 'orders' => 'Follow every order on its journey to the doorstep.', 'farmers' => 'The people at the heart of your marketplace.'][$section] }}</p></div><span class="date-chip"><x-admin-icon name="calendar" />{{ now('Asia/Phnom_Penh')->format('M j, Y') }}</span></div>

        @if($section === 'overview')
            <section class="welcome-banner"><div><span class="banner-tag"><span class="tiny-dot"></span> FARM TO COMMUNITY</span><h2>A thriving marketplace<br>starts with you.</h2><p>Keep your catalog fresh and your local growers connected.</p><a class="button light" href="{{ $admin ? route('admin.section', 'products') : '#admin-sign-in' }}">{{ $admin ? 'Manage products' : 'Open your workspace' }}<x-admin-icon name="arrow" /></a></div>
                <div class="harvest-art" aria-hidden="true"><div class="orbit orbit-one"></div><div class="orbit orbit-two"></div><svg viewBox="0 0 320 220" fill="none"><ellipse cx="166" cy="190" rx="117" ry="14" fill="#123F2D" opacity=".4"/><path d="M76 119h176l-23 65H100z" fill="#E4BF6E"/><path d="M84 137h160M91 157h145M120 121l8 62M159 121v62M199 121l-8 62" stroke="#B98A46" stroke-width="5"/><path d="M99 120c-16-18-8-48 14-52 25-4 37 24 21 52" fill="#DCE5B5"/><path d="M111 74c-18-6-22-24-16-35 18 3 26 19 22 34M116 70c-2-26 11-39 26-36 1 20-12 34-26 36" fill="#8DB87D"/><path d="M139 120c-15-20-6-42 15-46 20-4 37 18 25 46" fill="#D79661"/><path d="M154 78l-2-15m3 10 10-12" stroke="#81A969" stroke-width="6"/><path d="M190 120c-26-29-17-65 5-76 22 17 30 49 12 76" fill="#C3D398"/><path d="M199 116V58m0 27-14-12m14 27 13-17" stroke="#8DA96D" stroke-width="3"/><circle cx="224" cy="110" r="24" fill="#F1D68A"/><path d="m224 88 1-12m-1 9c12-15 19-6 11 1" stroke="#92AD6F" stroke-width="5"/><path d="M59 78c-9-8-8-19-5-24 10 2 16 11 13 20m-8 4 14-18" stroke="#A8C899" stroke-width="3"/><path d="m263 49 4-9 4 9 9 4-9 4-4 9-4-9-9-4z" fill="#D6B36B"/></svg><span class="art-label">Fresh roots. Stronger communities.</span></div>
            </section>
            <section class="metrics" aria-label="Marketplace summary">
                @foreach ([['wallet', 'Collected revenue', $admin ? '$'.number_format($revenue, 2) : '—', 'Paid, non-cancelled orders', 'green'], ['bag', 'Total orders', $admin ? number_format($orderCount) : '—', 'Across your marketplace', 'gold'], ['users', 'Registered farmers', $admin ? number_format($farmerCount) : '—', 'Our growing community', 'sage'], ['box', 'Live products', $admin ? number_format($productCount) : '—', 'Published and available', 'peach']] as [$icon, $label, $value, $note, $tone])
                    <article class="metric"><div class="metric-top"><span>{{ $label }}</span><span class="icon-tile {{ $tone }}"><x-admin-icon :name="$icon" /></span></div><strong>{{ $value }}</strong><small><span class="metric-dot"></span>{{ $note }}</small></article>
                @endforeach
            </section>
            <div class="overview-grid">
                <section class="panel sales-panel"><div class="panel-heading"><div><h2>Revenue overview</h2><p>Payments collected · USD</p></div><div class="segmented" aria-label="Revenue period"><a class="{{ $period === 'week' ? 'selected' : '' }}" href="?period=week">Week</a><a class="{{ $period === 'month' ? 'selected' : '' }}" href="?period=month">Month</a></div></div>
                    @if($admin)
                        <div class="chart-summary">${{ number_format($series->sum('total'), 2) }}<span>{{ $period === 'week' ? 'last 7 days' : 'last 6 months' }}</span></div>
                        <div class="bar-chart" role="img" aria-label="Revenue for the selected period. Individual values are listed beneath the chart.">
                        @foreach($series as $point)<div class="bar-column"><div class="bar-track"><div class="bar {{ $loop->last ? 'last' : '' }}" style="height: {{ $series->max('total') > 0 ? max(1, round($point['total'] / $series->max('total') * 100)) : 0 }}%" title="{{ $point['date'] }}: ${{ number_format($point['total'], 2) }}"></div></div><span>{{ $point['label'] }}</span><small>${{ number_format($point['total'], 0) }}</small></div>@endforeach
                        </div>
                        @if($series->sum('total') == 0)<p class="chart-note">No collected payments in this period yet.</p>@endif
                    @else
                        <div class="locked-chart"><div class="lock-circle"><x-admin-icon name="lock" /></div><strong>Your marketplace, at a glance.</strong><p>Sign in to see your live sales and activity.</p><div class="chart-grid"></div></div>
                    @endif
                </section>
                @if(!$admin)
                    <section class="panel login-panel" id="admin-sign-in"><span class="eyebrow">WELCOME BACK</span><h2>A fresh start awaits.</h2><p>Sign in to manage your marketplace.</p><form method="post" action="{{ route('admin.login') }}">@csrf<label for="email">Email address</label><input id="email" name="email" type="email" value="{{ old('email') }}" placeholder="you@example.com" autocomplete="username" required><label for="password">Password</label><input id="password" name="password" type="password" placeholder="Enter your password" autocomplete="current-password" required><button class="button primary full" type="submit">Sign in to dashboard<x-admin-icon name="arrow" /></button></form><small class="login-note"><x-admin-icon name="lock" />For authorized FarmYerng administrators.</small></section>
                @else
                    <section class="panel category-panel"><div class="panel-heading"><div><h2>Growing by category</h2><p>Your live product mix</p></div><x-admin-icon name="leaf" /></div>
                        @forelse($topCategories as $category)<div class="category-progress"><div><span>{{ $category->emoji }} {{ $category->name }}</span><strong>{{ $category->products_count }}</strong></div><div class="progress-track"><span style="width: {{ $productCount ? round($category->products_count / $productCount * 100) : 0 }}%"></span></div></div>@empty<p class="empty">Add categories to organize your harvest.</p>@endforelse
                        <a class="text-link" href="{{ route('admin.section', 'categories') }}">Manage categories <x-admin-icon name="arrow" /></a>
                    </section>
                @endif
            </div>
            <section class="panel recent-orders"><div class="panel-heading"><div><h2>Recent orders</h2><p>Fresh from your community</p></div><a class="text-link" href="{{ $admin ? route('admin.section', 'orders') : '#admin-sign-in' }}">View all orders<x-admin-icon name="arrow" /></a></div>
                @if($admin) @include('admin.orders-table', ['orders' => $recentOrders])
                @else <div class="empty-table"><x-admin-icon name="bag" /><strong>Every order is a new connection.</strong><p>Your recent orders will appear here after you sign in.</p></div>@endif
            </section>
            @if($admin)<div class="bottom-grid"><section class="panel"><div class="panel-heading"><div><h2>Meet your growers</h2><p>The farms behind the freshness</p></div><a class="text-link" href="{{ route('admin.section', 'farmers') }}">View all<x-admin-icon name="arrow" /></a></div>@forelse($farmers as $farm)<div class="farmer-line"><span class="farm-avatar">{{ $farm->emoji ?: '🌱' }}</span><div><strong>{{ $farm->name }}</strong><small>{{ $farm->province }}</small></div><span class="pill">{{ $farm->products_count }} products</span></div>@empty<p class="empty">No farms have joined yet.</p>@endforelse</section><section class="care-card"><x-admin-icon name="leaf" /><h2>A little care.<br>A bigger impact.</h2><p>{{ $pendingCount }} {{ $pendingCount === 1 ? 'order is' : 'orders are' }} waiting for confirmation.</p><a class="button light" href="{{ route('admin.section', ['section' => 'orders', 'status' => 'placed']) }}">Review orders<x-admin-icon name="arrow" /></a></section></div>@endif
        @else
            @include('admin.catalog')
        @endif
        <footer><span>FarmYerng <span class="footer-dot">·</span> Growing together, every day.</span><span>Made for our farming community <x-admin-icon name="leaf" /></span></footer>
    </main>
</div>
</body>
</html>
