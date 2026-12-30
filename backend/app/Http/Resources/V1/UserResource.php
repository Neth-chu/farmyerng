<?php

namespace App\Http\Resources\V1;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin User */
class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'phone' => $this->phone,
            'account_type' => $this->isFarmer() ? 'farmer' : 'customer',
            'is_admin' => (bool) $this->is_admin,
            'email_verified' => $this->email_verified_at !== null,
            'avatar' => $this->avatar,
            'has_password' => $this->password !== null,
            'google_linked' => $this->google_id !== null,
            'telegram_username' => $this->telegram_username,
            'created_at' => $this->created_at,
        ];
    }
}
