<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * One row per "Continue with Telegram" attempt, deleted once the app
     * collects its token.
     */
    public function up(): void
    {
        Schema::create('telegram_logins', function (Blueprint $table) {
            $table->id();
            // Sent through Telegram in the /start link.
            $table->string('code', 64)->unique();
            // Hash of the secret only the app knows; needed to collect the token.
            $table->string('poll_token_hash', 64);
            $table->string('device_name')->nullable();
            $table->foreignId('user_id')->nullable()->constrained()->cascadeOnDelete();
            $table->boolean('is_new_user')->default(false);
            $table->timestamp('completed_at')->nullable();
            $table->timestamp('expires_at')->index();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('telegram_logins');
    }
};
