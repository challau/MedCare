// Load Standard Checkout only when the signed-in customer starts a test payment.
(() => {
  let loading;
  function loadCheckout() {
    if (window.Razorpay) return Promise.resolve();
    if (!loading) {
      loading = new Promise((resolve, reject) => {
        const script = document.createElement('script');
        const timer = setTimeout(() => {
          script.remove();
          reject(new Error('Checkout timed out'));
        }, 15000);
        script.src = 'https://checkout.razorpay.com/v1/checkout.js';
        script.onload = () => { clearTimeout(timer); resolve(); };
        script.onerror = () => { clearTimeout(timer); reject(new Error('Checkout unavailable')); };
        document.head.appendChild(script);
      }).catch(error => { loading = undefined; throw error; });
    }
    return loading;
  }
  window.medCareCheckout = async (json) => {
    const { key, order_id, amount, currency } = JSON.parse(json);
    if (!key.startsWith('rzp_test_') || currency !== 'INR') throw new Error('Test mode only');
    await loadCheckout();
    return new Promise((resolve) => {
      const checkout = new window.Razorpay({
        key, order_id, amount, currency,
        name: 'MedCare', description: 'MedCare test order',
        theme: { color: '#006752' },
        handler: ({ razorpay_payment_id, razorpay_order_id, razorpay_signature }) =>
          resolve(JSON.stringify({ razorpay_payment_id, razorpay_order_id, razorpay_signature })),
        modal: { ondismiss: () => resolve('') },
        retry: { enabled: true },
      });
      checkout.open();
    });
  };
})();
