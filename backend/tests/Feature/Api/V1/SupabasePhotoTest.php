<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** PRODUCT_PHOTO_DISK=supabase: photos live in Supabase Storage. */
class SupabasePhotoTest extends TestCase
{
    use RefreshDatabase;

    public function test_customers_get_the_public_supabase_address(): void
    {
        config([
            'filesystems.photos' => 'supabase',
            'filesystems.disks.supabase.key' => 'key',
            'filesystems.disks.supabase.secret' => 'secret',
            'filesystems.disks.supabase.region' => 'eu-west-1',
            'filesystems.disks.supabase.bucket' => 'product-photos',
            'filesystems.disks.supabase.endpoint' => 'https://ref.supabase.co/storage/v1/s3',
            'filesystems.disks.supabase.url' => 'https://ref.supabase.co/storage/v1/object/public/product-photos',
        ]);
        $product = Product::factory()->create();
        $product->photos()->create(['path' => 'products/1/a.jpg', 'position' => 0]);

        $this->getJson("/api/v1/products/{$product->id}")
            ->assertOk()
            ->assertJsonPath('data.photo', 'https://ref.supabase.co/storage/v1/object/public/product-photos/products/1/a.jpg');
    }

    public function test_uploads_and_deletes_use_the_supabase_disk(): void
    {
        Storage::fake('supabase');
        config(['filesystems.photos' => 'supabase']);
        $user = User::factory()->create();
        Farmer::factory()->create(['user_id' => $user->id]);
        Sanctum::actingAs($user);

        $id = $this->post('/api/v1/farmer/products', [
            'status' => 'draft',
            'name' => 'Fresh mango',
            'photos' => [UploadedFile::fake()->image('mango.jpg')],
        ], ['Accept' => 'application/json'])->assertCreated()->json('data.id');

        $path = Product::findOrFail($id)->photos()->value('path');
        Storage::disk('supabase')->assertExists($path);

        $this->deleteJson("/api/v1/farmer/products/{$id}")->assertNoContent();
        Storage::disk('supabase')->assertMissing($path);
    }
}
