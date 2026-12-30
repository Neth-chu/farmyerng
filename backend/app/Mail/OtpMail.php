<?php

namespace App\Mail;

use App\Models\EmailOtp;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

/** The six-digit code for verifying an account or resetting a password. */
class OtpMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly string $code,
        public readonly string $purpose,
        public readonly string $name,
        public readonly int $minutes,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: $this->purpose === EmailOtp::RESET_PASSWORD
                ? "{$this->code} is your FarmYerng password reset code"
                : "{$this->code} is your FarmYerng verification code",
        );
    }

    public function content(): Content
    {
        return new Content(
            view: 'mail.otp',
            text: 'mail.otp-text',
            with: ['isReset' => $this->purpose === EmailOtp::RESET_PASSWORD],
        );
    }
}
