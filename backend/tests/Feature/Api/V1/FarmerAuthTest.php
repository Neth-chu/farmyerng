<?php

namespace Tests\Feature\Api\V1;

use App\Models\Farmer;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class FarmerAuthTest extends TestCase
{
    use RefreshDatabase;

    private const PHONE = '+85512345678';

    private const PASSWORD = 'Fresh2026!';

    private function farmerUser(array $overrides = []): User
    {
        $user = User::factory()->create($overrides + ['phone' => self::PHONE, 'phone_verified_at' => now(), 'password' => self::PASSWORD]);
        Farmer::factory()->create(['user_id' => $user->id]);

        return $user;
    }

    private function login(array $overrides = [])
    {
        return $this->postJson('/api/v1/auth/farmer/login', $overrides + [
            'phone' => self::PHONE,
            'password' => self::PASSWORD,
            'device_name' => 'test phone',
        ]);
    }

    public function test_a_farmer_signs_in_with_phone_and_password(): void
    {
        $user = $this->farmerUser();

        $response = $this->login(['phone' => '+855 12-345 678'])
            ->assertOk()
            ->assertJsonPath('user.id', $user->id)
            ->assertJsonPath('user.phone', self::PHONE)
            ->assertJsonPath('user.account_type', 'farmer');

        $this->getJson('/api/v1/auth/me', ['Authorization' => 'Bearer '.$response->json('token')])
            ->assertOk()
            ->assertJsonPath('data.account_type', 'farmer');
        $this->assertSame('test phone', $user->tokens()->first()->name);
    }

    public function test_a_wrong_password_is_refused(): void
    {
        $this->farmerUser();

        $this->login(['password' => 'Wrong2026!'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['phone' => 'Phone number or password is incorrect.'])
            ->assertJsonMissingPath('token');
    }

    public function test_an_unknown_number_gets_the_same_answer(): void
    {
        $this->login()
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['phone' => 'Phone number or password is incorrect.']);
    }

    public function test_a_customer_account_is_sent_to_customer_sign_in(): void
    {
        User::factory()->create(['phone' => self::PHONE, 'password' => self::PASSWORD]);

        $this->login()
            ->assertForbidden()
            ->assertJsonPath('error', 'wrong_account_type')
            ->assertJsonPath('account_type', 'customer')
            ->assertJsonMissingPath('token');
    }

    public function test_the_wrong_account_type_is_only_revealed_with_the_right_password(): void
    {
        User::factory()->create(['phone' => self::PHONE, 'password' => self::PASSWORD]);

        $this->login(['password' => 'Wrong2026!'])
            ->assertUnprocessable()
            ->assertJsonMissingPath('error');
    }

    public function test_the_phone_must_be_in_international_format(): void
    {
        $this->login(['phone' => '012345678'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['phone' => 'Enter a valid phone number.']);

        $this->login(['phone' => '', 'password' => ''])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['phone', 'password']);
    }

    public function test_customers_are_reported_as_customers(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user)->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.account_type', 'customer')
            ->assertJsonPath('data.phone', null);
    }
}
