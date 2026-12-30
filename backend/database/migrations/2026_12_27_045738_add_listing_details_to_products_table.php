<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Everything the farmer "Upload product" form collects, plus product photos.
 * Existing products keep working: they become "published" listings.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('products', function (Blueprint $table) {
            // Drafts may be saved before these are filled in.
            $table->foreignId('category_id')->nullable()->change();
            $table->decimal('price', 10, 2)->nullable()->change();
            $table->string('unit', 32)->nullable()->change();

            $table->text('description')->nullable();
            $table->string('variety', 120)->nullable();
            $table->string('province', 80)->nullable();
            $table->string('district', 80)->nullable();
            $table->string('commune', 80)->nullable();
            $table->string('village', 80)->nullable();

            $table->decimal('min_order', 10, 2)->nullable();
            $table->decimal('wholesale_price', 10, 2)->nullable();
            $table->unsignedTinyInteger('bulk_discount')->nullable(); // percent

            $table->decimal('stock_quantity', 12, 2)->nullable();
            $table->string('stock_unit', 32)->nullable();
            $table->decimal('low_stock_alert', 12, 2)->nullable();
            $table->date('harvested_on')->nullable();
            $table->date('next_harvest_on')->nullable();
            $table->string('availability', 20)->default('available');

            $table->boolean('is_organic')->nullable(); // null = not specified
            $table->boolean('chemical_free')->nullable();
            $table->string('production_method', 40)->nullable();
            $table->string('quality_grade', 20)->nullable();

            $table->boolean('farm_pickup')->default(true);
            $table->boolean('delivery')->default(true);
            $table->json('delivery_areas')->nullable();
            $table->decimal('delivery_fee', 10, 2)->nullable();
            $table->string('delivery_time', 40)->nullable();
            $table->string('pickup_location', 160)->nullable();
            $table->string('contact_phone', 20)->nullable();

            $table->string('status', 20)->default('published');
            $table->timestamp('publish_at')->nullable();

            $table->index(['farmer_id', 'status']);
        });

        Schema::create('product_photos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->string('path');
            $table->unsignedTinyInteger('position')->default(0); // 0 = main photo
            $table->timestamps();

            $table->index(['product_id', 'position']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('product_photos');

        Schema::table('products', function (Blueprint $table) {
            $table->dropIndex(['farmer_id', 'status']);
            $table->dropColumn([
                'description', 'variety', 'province', 'district', 'commune', 'village',
                'min_order', 'wholesale_price', 'bulk_discount',
                'stock_quantity', 'stock_unit', 'low_stock_alert', 'harvested_on', 'next_harvest_on', 'availability',
                'is_organic', 'chemical_free', 'production_method', 'quality_grade',
                'farm_pickup', 'delivery', 'delivery_areas', 'delivery_fee', 'delivery_time', 'pickup_location', 'contact_phone',
                'status', 'publish_at',
            ]);
        });
    }
};
