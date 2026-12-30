<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('admin:catalog-access {email} {--revoke : Remove admin access}')]
#[Description('Grant or revoke catalog admin access for an existing verified account')]
class GrantCatalogAdmin extends Command
{
    public function handle(): int
    {
        $user = User::where('email', strtolower(trim($this->argument('email'))))->first();
        if (! $user || (! $this->option('revoke') && (! $user->hasVerifiedEmail() || ! $user->password))) {
            $this->error('Use an existing account with a verified email and password.');

            return self::FAILURE;
        }
        $user->is_admin = ! $this->option('revoke');
        $user->save();
        $this->info($user->is_admin ? 'Catalog admin access granted.' : 'Catalog admin access revoked.');

        return self::SUCCESS;
    }
}
