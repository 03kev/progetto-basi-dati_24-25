<?php
require_once __DIR__ . '/../shared/config.php';

page_header('Aurora Outfit - Accesso');
?>

<div class="card shadow-sm mb-4">
  <div class="card-body">
    <p class="mb-1 text-muted">Portale gestionale catena negozi</p>
    <p class="mb-0">Accedi con il tuo profilo per gestire negozi, fornitori, ordini e acquisti clienti.</p>
  </div>
</div>

<div class="row g-4">
  <div class="col-md-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h5">Login Manager</h2>
        <form method="post" action="login.php">
          <input type="hidden" name="role" value="MANAGER">
          <div class="mb-3">
            <label class="form-label">Email</label>
            <input class="form-control" type="email" name="email" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Password</label>
            <input class="form-control" type="password" name="password" required>
          </div>
          <button class="btn btn-primary" type="submit">Accedi come Manager</button>
        </form>
      </div>
    </div>
  </div>

  <div class="col-md-6">
    <div class="card shadow-sm">
      <div class="card-body">
        <h2 class="h5">Login Cliente</h2>
        <form method="post" action="login.php">
          <input type="hidden" name="role" value="CLIENTE">
          <div class="mb-3">
            <label class="form-label">Email</label>
            <input class="form-control" type="email" name="email" required>
          </div>
          <div class="mb-3">
            <label class="form-label">Password</label>
            <input class="form-control" type="password" name="password" required>
          </div>
          <button class="btn btn-success" type="submit">Accedi come Cliente</button>
        </form>
      </div>
    </div>
  </div>
</div>

<div class="mt-4 text-center">
  <p class="mb-2">Non hai ancora un account cliente?</p>
  <a class="btn btn-outline-success" href="register.php">Registrati come Cliente</a>
</div>

<?php
page_footer();
