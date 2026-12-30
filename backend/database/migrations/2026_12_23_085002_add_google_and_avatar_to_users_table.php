<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Google sign-in, profile pictures and email verification.
     */
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            // Google's stable account id ("sub"); never the email.
            $table->string('google_id')->nullable()->unique()->after('password');
            $table->string('avatar', 2048)->nullable()->after('google_id');
        });

        // Accounts made before email verification existed stay usable.
        DB::table('users')
            ->whereNotNull('email')
            ->whereNull('email_verified_at')
            ->update(['email_verified_at' => now()]);
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropUnique(['google_id']);
            $table->dropColumn(['google_id', 'avatar']);
        });
    }
};
