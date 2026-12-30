<section class="panel catalog-panel">
    <div class="catalog-toolbar"><form class="search-form" method="get" action="{{ route('admin.section', $section) }}"><label class="search-field"><x-admin-icon name="search" /><input type="search" name="q" value="{{ request('q') }}" placeholder="Search {{ $section }}…" aria-label="Search {{ $section }}" maxlength="100"></label>
        @if($section === 'orders')<select name="status" aria-label="Filter by order status"><option value="">All statuses</option>@foreach(['placed', 'confirmed', 'preparing', 'out_for_delivery', 'delivered', 'cancelled'] as $state)<option value="{{ $state }}" @selected(request('status') === $state)>{{ ucfirst(str_replace('_', ' ', $state)) }}</option>@endforeach</select>@endif
        <button class="button secondary">Search</button>@if(request('q') || request('status'))<a class="text-link" href="{{ route('admin.section', $section) }}">Clear</a>@endif</form>
        @if($section === 'categories')<button class="button primary" data-dialog="category-new"><x-admin-icon name="plus" />Add category</button>@endif
    </div>
    @if($section === 'orders')
        @include('admin.orders-table', ['orders' => $records])
    @elseif($section === 'products')
        <p class="catalog-note">Changes here also appear in the customer app. Draft and paused listings remain hidden.</p>
        <div class="table-scroll"><table><thead><tr><th>Product</th><th>Farm</th><th>Category</th><th>Price</th><th>Listing</th><th>Availability</th><th><span class="sr-only">Actions</span></th></tr></thead><tbody>
        @forelse($records as $product)<tr><td><div class="product-cell">@if($product->photos->first())<img src="{{ $product->photos->first()->url() }}" width="44" height="44" loading="lazy" alt="">@else<span class="product-placeholder">{{ $product->emoji ?: '🌱' }}</span>@endif<strong>{{ $product->name }}</strong></div></td><td>{{ $product->farmer?->name }}</td><td>{{ $product->category?->name ?? 'Uncategorized' }}</td><td class="strong">{{ $product->price === null ? 'Not set' : '$'.number_format((float) $product->price, 2) }}<small class="unit">/ {{ $product->unit }}</small></td><td><span class="status status-{{ $product->status }}">{{ ucfirst($product->status) }}</span></td><td>{{ ucfirst(str_replace('_', ' ', $product->availability ?? 'available')) }}</td><td><button class="icon-button" data-dialog="product-{{ $product->id }}" aria-label="Edit {{ $product->name }}"><x-admin-icon name="edit" /></button></td></tr>
        @empty<tr><td colspan="7"><div class="empty-table"><x-admin-icon name="box" /><strong>No products found.</strong><p>Products created by farmers will appear here.</p></div></td></tr>@endforelse
        </tbody></table></div>
    @elseif($section === 'categories')
        <div class="category-cards">@forelse($records as $category)<article class="category-card"><span class="category-emoji">{{ $category->emoji }}</span><h2>{{ $category->name }}</h2><p>{{ $category->products_count }} products <span>·</span> {{ $category->slug }}</p><button class="button secondary" data-dialog="category-{{ $category->id }}"><x-admin-icon name="edit" />Edit category</button></article>@empty<div class="empty-table"><x-admin-icon name="tag" /><strong>No categories found.</strong><p>Add a category to organize your products.</p></div>@endforelse</div>
    @else
        <div class="category-cards">@forelse($records as $farm)<article class="category-card farmer-card"><span class="category-emoji">{{ $farm->emoji ?: '🌱' }}</span><h2>{{ $farm->name }}</h2><p>{{ $farm->province }}</p><p>{{ $farm->specialty }}</p><div class="farm-stats"><span>{{ $farm->products_count }} products</span><span>★ {{ number_format($farm->rating, 1) }}</span></div></article>@empty<div class="empty-table"><x-admin-icon name="users" /><strong>No farmers found.</strong><p>Registered farms will appear here.</p></div>@endforelse</div>
    @endif
    <nav class="pagination" aria-label="Pagination"><span>{{ $records->total() ? $records->firstItem().'–'.$records->lastItem() : '0' }} of {{ $records->total() }} {{ $section }}</span><div>@if($records->previousPageUrl())<a class="button secondary" href="{{ $records->previousPageUrl() }}">Previous</a>@endif<span>Page {{ $records->currentPage() }} of {{ $records->lastPage() }}</span>@if($records->nextPageUrl())<a class="button secondary" href="{{ $records->nextPageUrl() }}">Next<x-admin-icon name="arrow" /></a>@endif</div></nav>
</section>

@if($section === 'products')
    @foreach($records as $product)
        @php($editing = old('_editing') === 'product-'.$product->id)
        <dialog id="product-{{ $product->id }}" @if($editing) data-reopen @endif><form action="{{ route('admin.product.update', $product) }}" method="post">@csrf @method('PATCH')<input type="hidden" name="_editing" value="product-{{ $product->id }}"><div class="dialog-heading"><div><span class="eyebrow">CUSTOMER CATALOG</span><h2>Edit product</h2></div><button type="button" class="icon-button" data-close aria-label="Close">×</button></div><p class="muted">{{ $product->farmer?->name }} · {{ ucfirst($product->status) }}</p>
            <label for="name-{{ $product->id }}">Product name</label><input id="name-{{ $product->id }}" name="name" value="{{ $editing ? old('name') : $product->name }}" maxlength="120" required>
            <div class="form-columns"><div><label for="price-{{ $product->id }}">Price (USD / {{ $product->unit }})</label><input id="price-{{ $product->id }}" name="price" type="number" min="0.01" max="99999" step="0.01" value="{{ $editing ? old('price') : $product->price }}" required></div><div><label for="cat-{{ $product->id }}">Category</label><select id="cat-{{ $product->id }}" name="category" required><option value="">Choose category</option>@foreach($categories as $category)<option value="{{ $category->slug }}" @selected(($editing ? old('category') : $product->category?->slug) === $category->slug)>{{ $category->name }}</option>@endforeach</select></div></div>
            <label for="availability-{{ $product->id }}">Availability</label><select id="availability-{{ $product->id }}" name="availability">@foreach(['available', 'limited', 'out_of_stock', 'seasonal'] as $availability)<option value="{{ $availability }}" @selected(($editing ? old('availability') : $product->availability) === $availability)>{{ ucfirst(str_replace('_', ' ', $availability)) }}</option>@endforeach</select>
            <div class="dialog-actions"><button type="button" class="button secondary" data-close>Cancel</button><button class="button primary">Save changes<x-admin-icon name="check" /></button></div>
        </form></dialog>
    @endforeach
@elseif($section === 'categories')
    @foreach($records->collect()->prepend(null) as $category)
        @php($dialogId = $category ? 'category-'.$category->id : 'category-new')
        @php($editing = old('_editing') === $dialogId)
        <dialog id="{{ $dialogId }}" @if($editing) data-reopen @endif><form action="{{ $category ? route('admin.category.update', $category) : route('admin.category.store') }}" method="post">@csrf @if($category) @method('PATCH') @endif<input type="hidden" name="_editing" value="{{ $dialogId }}"><div class="dialog-heading"><div><span class="eyebrow">ORGANIZE YOUR HARVEST</span><h2>{{ $category ? 'Edit category' : 'Add category' }}</h2></div><button type="button" class="icon-button" data-close aria-label="Close">×</button></div>
            <label for="{{ $dialogId }}-name">Category name</label><input id="{{ $dialogId }}-name" name="name" value="{{ $editing ? old('name') : $category?->name }}" maxlength="80" placeholder="Fresh vegetables" required>
            @if(!$category)<label for="slug">Category ID</label><input id="slug" name="slug" value="{{ $editing ? old('slug') : '' }}" pattern="[a-z0-9]+(-[a-z0-9]+)*" maxlength="64" placeholder="fresh-vegetables" required><small class="field-note">Lowercase letters, numbers, and hyphens. This ID stays permanent.</small>@endif
            <div class="form-columns"><div><label for="{{ $dialogId }}-emoji">Emoji</label><input id="{{ $dialogId }}-emoji" name="emoji" value="{{ $editing ? old('emoji') : ($category?->emoji ?? '🌱') }}" maxlength="16" required></div><div><label for="{{ $dialogId }}-sort">Display order</label><input id="{{ $dialogId }}-sort" name="sort_order" type="number" min="0" max="9999" value="{{ $editing ? old('sort_order') : ($category?->sort_order ?? 0) }}" required></div></div>
            <div class="dialog-actions"><button type="button" class="button secondary" data-close>Cancel</button><button class="button primary">{{ $category ? 'Save changes' : 'Add category' }}<x-admin-icon name="check" /></button></div>
        </form></dialog>
    @endforeach
@endif
