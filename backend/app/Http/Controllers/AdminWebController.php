<?php

namespace App\Http\Controllers;

use App\Http\Requests\AdminDashboardRequest;
use App\Http\Requests\Api\V1\AdminCategoryRequest;
use App\Http\Requests\Api\V1\AdminProductRequest;
use App\Http\Requests\Api\V1\Auth\LoginRequest;
use App\Models\Category;
use App\Models\Product;
use App\Services\AdminOverviewService;
use App\Services\FarmerProductService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;

class AdminWebController extends Controller
{
    public function show(AdminDashboardRequest $request, AdminOverviewService $overview, string $section = 'overview'): View
    {
        $admin = $request->user()?->can('manage-catalog') ?? false;
        $period = $request->validated('period', 'week');
        $data = $admin
            ? ($section === 'overview' ? $overview->overview($period) : $overview->listing($section, $request->validated()))
            : [];

        return view('admin.dashboard', ['section' => $section, 'admin' => $admin, 'period' => $period, ...$data]);
    }

    public function login(LoginRequest $request): RedirectResponse
    {
        if (! Auth::attempt([
            'email' => $request->validated('email'),
            'password' => $request->validated('password'),
            'is_admin' => true,
            fn ($query) => $query->whereNotNull('email_verified_at'),
        ])) {
            throw ValidationException::withMessages(['email' => 'Sign in with a verified admin account and the correct password.']);
        }
        $request->session()->regenerate();

        return redirect()->intended(route('admin.home'));
    }

    public function logout(Request $request): RedirectResponse
    {
        Auth::guard('web')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('admin.home');
    }

    public function updateProduct(AdminProductRequest $request, Product $product, FarmerProductService $service): RedirectResponse
    {
        $service->edit($product, $request->validated(), [], []);

        return redirect()->route('admin.section', 'products')->with('status', 'Product updated. Changes are available in the customer catalog.');
    }

    public function storeCategory(AdminCategoryRequest $request): RedirectResponse
    {
        Category::create($request->validated());

        return redirect()->route('admin.section', 'categories')->with('status', 'Category added to the customer catalog.');
    }

    public function updateCategory(AdminCategoryRequest $request, Category $category): RedirectResponse
    {
        $category->update($request->validated());

        return redirect()->route('admin.section', 'categories')->with('status', 'Category updated.');
    }
}
