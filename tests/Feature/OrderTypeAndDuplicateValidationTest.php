<?php

namespace Tests\Feature;

use App\Livewire\Pos;
use App\Livewire\Produk;
use App\Models\ApiToken;
use App\Models\Category;
use App\Models\Order;
use App\Models\Product;
use App\Models\Store;
use App\Models\Topping;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Livewire\Livewire;
use Spatie\Permission\Models\Role;
use Tests\TestCase;

class OrderTypeAndDuplicateValidationTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;
    private Store $store;
    private Category $category;
    private Product $product;
    private Topping $topping;

    protected function setUp(): void
    {
        parent::setUp();

        Role::firstOrCreate(['name' => 'admin', 'guard_name' => 'web']);
        Role::firstOrCreate(['name' => 'kasir', 'guard_name' => 'web']);

        $this->store = Store::create([
            'name' => 'Toko Uji',
            'slug' => 'toko-uji',
        ]);

        $this->admin = User::create([
            'username' => 'admin_test_' . uniqid(),
            'password' => Hash::make('secret'),
            'store_id' => $this->store->id,
        ]);
        $this->admin->assignRole('admin');

        $this->category = Category::create([
            'store_id' => $this->store->id,
            'name' => 'Minuman',
            'slug' => 'minuman',
            'allow_topping' => true,
        ]);

        $this->product = Product::create([
            'store_id' => $this->store->id,
            'category_id' => $this->category->id,
            'name' => 'Es Teh',
            'slug' => 'es-teh',
            'base_price' => 5000,
            'is_active' => true,
        ]);

        $this->topping = Topping::create([
            'store_id' => $this->store->id,
            'name' => 'Jelly',
            'price' => 2000,
            'is_active' => true,
        ]);
    }

    public function test_duplicate_product_name_with_different_price_shows_validation_error_instead_of_500(): void
    {
        $this->actingAs($this->admin);

        Livewire::test(Produk::class)
            ->set('name', 'Es Teh')
            ->set('category_id', $this->category->id)
            ->set('base_price', 8000)
            ->call('save')
            ->assertHasErrors(['name']);

        $this->assertDatabaseCount('products', 1);
    }

    public function test_duplicate_category_and_topping_names_show_validation_errors(): void
    {
        $this->actingAs($this->admin);

        Livewire::test(Produk::class)
            ->set('categoryName', 'Minuman')
            ->call('saveCategory')
            ->assertHasErrors(['categoryName']);

        Livewire::test(Produk::class)
            ->set('toppingName', 'jelly')
            ->set('toppingPrice', 3500)
            ->call('saveTopping')
            ->assertHasErrors(['toppingName']);
    }

    public function test_web_pos_delivery_requires_delivery_fee_and_saves_total_and_receipt(): void
    {
        $this->actingAs($this->admin);

        Livewire::test(Pos::class)
            ->call('selectProduct', $this->product->id)
            ->call('addToCart')
            ->call('openPaymentModal')
            ->set('customerName', 'Budi')
            ->set('orderType', 'delivery')
            ->set('paymentMethod', 'cash')
            ->set('amountPaid', 20000)
            ->call('processPayment')
            ->assertHasErrors(['deliveryFee']);

        Livewire::test(Pos::class)
            ->call('selectProduct', $this->product->id)
            ->call('addToCart')
            ->call('openPaymentModal')
            ->set('customerName', 'Budi')
            ->set('orderType', 'delivery')
            ->set('deliveryFee', 7000)
            ->set('paymentMethod', 'cash')
            ->set('amountPaid', 20000)
            ->call('processPayment')
            ->assertHasNoErrors();

        $order = Order::first();
        $this->assertNotNull($order);
        $this->assertSame('delivery', $order->order_type);
        $this->assertEquals(5000.0, (float) $order->subtotal);
        $this->assertEquals(7000.0, (float) $order->delivery_fee);
        $this->assertEquals(12000.0, (float) $order->total);

        $receipt = $order->receiptData('admin', 8000);
        $this->assertSame('Delivery', $receipt['order_type']);
        $this->assertEquals(5000.0, $receipt['subtotal']);
        $this->assertEquals(7000.0, $receipt['delivery_fee']);
        $this->assertEquals(12000.0, $receipt['total']);
    }

    public function test_api_order_sync_and_history_include_order_type_and_delivery_fee(): void
    {
        $plainToken = ApiToken::issueFor($this->admin);

        $response = $this->withHeader('X-Api-Token', $plainToken)
            ->postJson('/api/orders/sync', [
                'invoice_number' => 'INV-TEST-001',
                'customer_name' => 'Siti',
                'order_type' => 'delivery',
                'delivery_fee' => 10000,
                'payment_method' => 'qris',
                'status' => 'completed',
                'items' => [
                    [
                        'product_id' => $this->product->id,
                        'quantity' => 2,
                    ],
                ],
            ]);

        $response->assertStatus(201);

        $order = Order::where('invoice_number', 'INV-TEST-001')->first();
        $this->assertNotNull($order);
        $this->assertSame('delivery', $order->order_type);
        $this->assertEquals(10000.0, (float) $order->subtotal);
        $this->assertEquals(10000.0, (float) $order->delivery_fee);
        $this->assertEquals(20000.0, (float) $order->total);

        $history = $this->withHeader('X-Api-Token', $plainToken)
            ->getJson('/api/orders');

        $history->assertStatus(200)
            ->assertJsonPath('data.0.order_type', 'delivery')
            ->assertJsonPath('data.0.delivery_fee', 10000)
            ->assertJsonPath('data.0.total', 20000);
    }
}
