<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use App\Models\Concerns\BelongsToTenant;
use Illuminate\Database\Eloquent\Model;

class Order extends Model
{
    use HasFactory, HasUuids, BelongsToTenant;

    protected $keyType = 'string';
    public $incrementing = false;

    protected $fillable = [
        'store_id',
        'invoice_number',
        'client_uuid',
        'customer_name',
        'order_type',
        'subtotal',
        'delivery_fee',
        'total',
        'payment_method',
        'status',
        'created_at',
    ];

    public static function typeLabel(?string $type): string
    {
        return match ($type) {
            'take_away' => 'Take Away',
            'delivery'  => 'Delivery',
            default     => 'Minum di Tempat',
        };
    }

    public function items()
    {
        return $this->hasMany(OrderItem::class);
    }

    /**
     * Data struk untuk cetak langsung ke printer thermal (public/js/thermal-printer.js).
     * $kasir / $kembalian null = baris tersebut tidak dicetak.
     */
    public function receiptData(?string $kasir = null, int|float|null $kembalian = null, bool $reprint = false): array
    {
        $this->loadMissing('items.toppings');
        $setting = ReceiptSetting::current();

        return $setting->printOptions() + [
            'invoice'      => $this->invoice_number,
            'date'         => $this->created_at?->format('d/m/Y H:i'),
            'kasir'        => $kasir,
            'customer'     => $this->customer_name,
            'order_type'   => self::typeLabel($this->order_type),
            'items'        => $this->items->map(fn (OrderItem $item) => [
                'name'     => trim($item->product_name.($item->variant_name ? ' - '.$item->variant_name : '')),
                'qty'      => (int) $item->quantity,
                'price'    => (float) $item->price,
                'subtotal' => (float) $item->subtotal,
                'toppings' => $item->toppings->map(fn ($topping) => [
                    'name'  => $topping->topping_name,
                    'price' => (float) $topping->price,
                ])->values()->all(),
            ])->values()->all(),
            'subtotal'     => (float) $this->subtotal,
            'delivery_fee' => (float) ($this->delivery_fee ?? 0),
            'total'        => (float) $this->total,
            'method'       => $this->payment_method,
            'paid'         => $this->payment_method === 'cash' && $kembalian !== null ? (float) $this->total + $kembalian : null,
            'change'       => $this->payment_method === 'cash' && $kembalian !== null ? (float) $kembalian : null,
            'reprint'      => $reprint,
        ];
    }
}
