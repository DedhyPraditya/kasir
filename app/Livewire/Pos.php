<?php

namespace App\Livewire;

use App\Models\Category;
use App\Models\Product;
use App\Models\Topping;
use App\Models\Order;
use App\Services\QrisService;
use Endroid\QrCode\QrCode;
use Endroid\QrCode\Writer\PngWriter;
use Illuminate\Support\Facades\DB;
use Livewire\Component;
use Illuminate\Support\Str;

class Pos extends Component
{
    public $cart = [];
    
    // Search & Filter State
    public $search = '';
    public $selectedCategory = '';

    // Modal Product State
    public $showModal = false;
    public $selectedProduct = null;
    public $selectedVariant = null;
    public $selectedToppings = [];
    public $quantity = 1;

    // Modal Payment State
    public $showPaymentModal = false;
    public $paymentMethod = 'cash';
    public $orderType = 'dine_in';
    public $deliveryFee = '';
    public $customerName = '';
    public $amountPaid = '';

    // Modal Receipt State
    public $showReceiptModal = false;
    public $lastOrder = null;
    public $lastKembalian = 0;

    public function selectProduct($productId)
    {
        $this->selectedProduct = Product::with(['category', 'variants' => function($query) {
            $query->where('is_active', true);
        }])->find($productId);
        if ($this->selectedProduct) {
            if ($this->selectedProduct->variants->count() > 0) {
                $this->selectedVariant = $this->selectedProduct->variants->first()->id;
            } else {
                $this->selectedVariant = null;
            }
            $this->selectedToppings = [];
            $this->quantity = 1;
            $this->showModal = true;
        }
    }

    public function closeModal()
    {
        $this->showModal = false;
        $this->selectedProduct = null;
        $this->selectedVariant = null;
        $this->selectedToppings = [];
        $this->quantity = 1;
    }

    public function addToCart()
    {
        if (!$this->selectedProduct) return;

        $variant = null;
        if ($this->selectedVariant) {
            $variant = $this->selectedProduct->variants->where('id', $this->selectedVariant)->first();
        }

        $toppings = Topping::whereIn('id', $this->selectedToppings)->get();
        
        $basePrice = $variant ? $variant->price : $this->selectedProduct->base_price;
        $toppingsPrice = $toppings->sum('price');
        $itemPrice = $basePrice + $toppingsPrice;
        $subtotal = $itemPrice * $this->quantity;

        $cartItemId = uniqid();

        $this->cart[] = [
            'id' => $cartItemId,
            'product_id' => $this->selectedProduct->id,
            'product_name' => $this->selectedProduct->name,
            'variant_id' => $variant ? $variant->id : null,
            'variant_name' => $variant ? $variant->name : null,
            'toppings' => $toppings->map(function($t) {
                return ['id' => $t->id, 'name' => $t->name, 'price' => $t->price];
            })->toArray(),
            'quantity' => $this->quantity,
            'price' => $itemPrice,
            'subtotal' => $subtotal,
        ];

        $this->closeModal();
    }

    public function removeFromCart($cartItemId)
    {
        $this->cart = collect($this->cart)->reject(function ($item) use ($cartItemId) {
            return $item['id'] === $cartItemId;
        })->values()->toArray();
    }

    public function getSubtotalProperty()
    {
        return collect($this->cart)->sum('subtotal');
    }

    public function getDeliveryFeeAmountProperty()
    {
        return $this->orderType === 'delivery' && is_numeric($this->deliveryFee)
            ? max(0, (float) $this->deliveryFee)
            : 0.0;
    }

    public function getTotalProperty()
    {
        return $this->subtotal + $this->deliveryFeeAmount;
    }

    public function updatedOrderType($value): void
    {
        if ($value !== 'delivery') {
            $this->deliveryFee = '';
            $this->resetValidation('deliveryFee');
        }
    }

    public function getQrisImageProperty()
    {
        if ($this->paymentMethod !== 'qris' || $this->total <= 0) {
            return null;
        }

        $qris = app(QrisService::class);
        $staticPayload = $qris->getActivePayload();

        if (! $staticPayload) {
            return null;
        }

        $payload = $qris->generateDynamicPayload($staticPayload, (float) $this->total);
        $qrCode = new QrCode(data: $payload, size: 300, margin: 10);
        $result = (new PngWriter())->write($qrCode);

        return $result->getDataUri();
    }

    public function openPaymentModal()
    {
        if (empty($this->cart)) return;
        $this->showPaymentModal = true;
        $this->paymentMethod = 'cash';
        $this->orderType = 'dine_in';
        $this->deliveryFee = '';
        $this->amountPaid = '';
        $this->customerName = '';
    }

    public function closePaymentModal()
    {
        $this->showPaymentModal = false;
        $this->resetValidation();
    }

    public function processPayment()
    {
        if (empty($this->cart)) return;

        // H2: Hitung ulang produk, varian, topping, dan harga langsung dari database (jangan percaya state klien).
        $productIds = collect($this->cart)->pluck('product_id')->filter()->unique()->all();
        $toppingIds = collect($this->cart)->flatMap(fn ($i) => collect($i['toppings'] ?? [])->pluck('id'))->filter()->unique()->all();

        $products = Product::with('variants')->whereIn('id', $productIds)->get()->keyBy('id');
        $toppings = Topping::whereIn('id', $toppingIds)->get()->keyBy('id');

        $verifiedLines = [];
        foreach ($this->cart as $item) {
            $qty = max(1, min(1000, (int) ($item['quantity'] ?? 1)));
            $product = $products->get($item['product_id'] ?? null);
            if (! $product) {
                continue;
            }

            $variant = null;
            if (! empty($item['variant_id'])) {
                $variant = $product->variants->firstWhere('id', $item['variant_id']);
                if (! $variant) {
                    continue;
                }
            }

            $lineToppings = [];
            foreach ($item['toppings'] ?? [] as $tData) {
                $topping = $toppings->get($tData['id'] ?? null);
                if ($topping) {
                    $lineToppings[] = $topping;
                }
            }

            $unitPrice = (float) ($variant ? $variant->price : $product->base_price) + collect($lineToppings)->sum('price');
            $verifiedLines[] = [
                'product' => $product,
                'variant' => $variant,
                'toppings' => $lineToppings,
                'quantity' => $qty,
                'price' => $unitPrice,
                'subtotal' => $unitPrice * $qty,
            ];
        }

        if (empty($verifiedLines)) {
            $this->cart = [];
            $this->showPaymentModal = false;
            return;
        }

        $subtotal = collect($verifiedLines)->sum('subtotal');
        $deliveryFee = $this->orderType === 'delivery' && is_numeric($this->deliveryFee)
            ? max(0, (float) $this->deliveryFee)
            : 0.0;
        $total = $subtotal + $deliveryFee;

        $this->validate([
            'customerName' => 'required|string|max:255',
            'orderType' => 'required|in:dine_in,take_away,delivery',
            'deliveryFee' => $this->orderType === 'delivery' ? 'required|numeric|min:0' : 'nullable',
            'paymentMethod' => 'required|in:cash,qris',
            'amountPaid' => $this->paymentMethod === 'cash' ? 'required|numeric|min:' . $total : 'nullable',
        ], [
            'customerName.required' => 'Nama pelanggan wajib diisi sebelum membayar.',
            'deliveryFee.required' => 'Ongkos kirim wajib diisi untuk pesanan Delivery.',
            'deliveryFee.numeric' => 'Ongkos kirim harus berupa angka.',
            'deliveryFee.min' => 'Ongkos kirim tidak boleh kurang dari 0.',
            'amountPaid.required' => 'Nominal uang harus diisi jika bayar tunai.',
            'amountPaid.min' => 'Nominal uang tidak cukup! Minimal Rp ' . number_format($total, 0, ',', '.'),
        ]);

        // H1: Generate Invoice dengan sufiks 2 karakter acak untuk mencegah tabrakan di detik yang sama
        $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
        $suffix = $chars[random_int(0, strlen($chars) - 1)] . $chars[random_int(0, strlen($chars) - 1)];
        $invoiceNumber = 'INV-' . date('Ymd-His') . '-' . $suffix;

        // H2 & L7: Simpan Order + Items dalam satu transaksi database
        $order = DB::transaction(function () use ($invoiceNumber, $subtotal, $deliveryFee, $total, $verifiedLines) {
            $order = Order::create([
                'invoice_number' => $invoiceNumber,
                'customer_name' => $this->customerName,
                'order_type' => $this->orderType,
                'subtotal' => $subtotal,
                'delivery_fee' => $deliveryFee,
                'total' => $total,
                'payment_method' => $this->paymentMethod,
                'status' => 'completed',
            ]);

            foreach ($verifiedLines as $line) {
                $orderItem = $order->items()->create([
                    'product_id' => $line['product']->id,
                    'variant_id' => $line['variant']?->id,
                    'product_name' => $line['product']->name,
                    'variant_name' => $line['variant']?->name,
                    'quantity' => $line['quantity'],
                    'price' => $line['price'],
                    'subtotal' => $line['subtotal'],
                ]);

                foreach ($line['toppings'] as $topping) {
                    $orderItem->toppings()->create([
                        'topping_id' => $topping->id,
                        'topping_name' => $topping->name,
                        'price' => $topping->price,
                    ]);
                }
            }

            return $order;
        });

        $kembalian = $this->paymentMethod === 'cash' ? ((int)$this->amountPaid - $total) : 0;
        
        $this->lastOrder = Order::with('items.toppings')->find($order->id);
        $this->lastKembalian = $kembalian;

        $this->cart = [];
        $this->showPaymentModal = false;
        $this->showReceiptModal = true;
    }

    public function filterCategory($categoryId = '')
    {
        $this->selectedCategory = $categoryId;
    }

    public function resetSearch()
    {
        $this->search = '';
    }

    public function render()
    {
        $categories = Category::has('products')->orderBy('name')->get();

        $productsQuery = Product::where('is_active', true)
            ->with(['category', 'variants' => function($query) {
                $query->where('is_active', true);
            }]);

        if (!empty($this->search)) {
            $productsQuery->where('name', 'like', '%' . trim($this->search) . '%');
        }

        if (!empty($this->selectedCategory)) {
            $productsQuery->where('category_id', $this->selectedCategory);
        }

        return view('livewire.pos', [
            'products' => $productsQuery->orderBy('name')->get(),
            'categories' => $categories,
            'toppings' => Topping::where('is_active', true)->get(),
        ])->layout('layouts.app');
    }
}
